# frozen_string_literal: true

module RecordingStudioNotifications
  module Api
    class Preferences
      TITLE = "Show notification preferences"
      OPENAPI = ResponseSchemas.documented(
        {
          title: TITLE,
          summary: TITLE,
          description: ToolDescriptions::PREFERENCES,
          tags: ["Notifications"]
        },
        "The saved preference rows and the registered types this person may manage.",
        ResponseSchemas::PREFERENCES
      ).freeze

      def self.call(context)
        recipient = Gate.authorize_preferences!(context)
        Serialize.preferences(recipient: recipient, root_recording: context.root_recording)
      end
    end

    class UpdatePreferences
      TITLE = "Update notification preferences"
      OPENAPI = ResponseSchemas.documented(
        {
          title: TITLE,
          summary: TITLE,
          description: ToolDescriptions::UPDATE_PREFERENCES,
          tags: ["Notifications"]
        },
        "The preference rows and registered types after the change.",
        ResponseSchemas::PREFERENCES
      ).freeze
      INPUT_CONTRACT = {
        reject_unknown: true,
        fields: {
          notification_type: {
            type: :string,
            required: true,
            description: ToolDescriptions::NOTIFICATION_TYPE
          },
          channel: {
            type: :string,
            required: false,
            description: ToolDescriptions::CHANNEL
          },
          enabled: {
            type: :boolean,
            required: false,
            description: ToolDescriptions::ENABLED
          },
          cadence: {
            type: :string,
            required: false,
            description: ToolDescriptions::CADENCE
          }
        }
      }.freeze

      def self.call(context)
        recipient = Gate.authorize_preferences!(context)
        attributes = Gate.request_payload(context)
        notification_type = attributes[:notification_type]
        raise RecordingStudioApi::InvalidActionInputError, "notification_type is required" if notification_type.blank?

        catalog = Services::PreferenceCatalog.new(
          recipient: recipient,
          root_recording: context.root_recording
        )
        type = catalog.find_type(notification_type)
        reject_unknown_type!(catalog) unless type
        reject_unknown_channel!(catalog, type, attributes[:channel])
        reject_unknown_cadence!(catalog, type, attributes[:cadence])

        write_channel!(recipient, notification_type, attributes)
        write_cadence!(recipient, notification_type, attributes)
        Serialize.preferences(recipient: recipient, root_recording: context.root_recording)
      rescue ArgumentError, ActiveRecord::RecordInvalid => e
        raise RecordingStudioApi::InvalidActionInputError, e.message
      end

      def self.write_channel!(recipient, notification_type, attributes)
        channel = attributes[:channel]
        return if channel.blank?
        return unless attributes.key?(:enabled)

        Preference.set!(
          recipient: recipient,
          notification_type: notification_type,
          channel: channel,
          enabled: attributes[:enabled]
        )
      end

      def self.write_cadence!(recipient, notification_type, attributes)
        cadence = attributes[:cadence]
        return if cadence.blank?

        Preference.set_cadence!(
          recipient: recipient,
          notification_type: notification_type,
          cadence: cadence
        )
      end

      def self.reject_unknown_type!(catalog)
        allowed = catalog.allowed_type_keys
        reject!(
          "invalid_notification_type",
          "Unknown notification_type. Allowed values: #{allowed.join(', ')}. " \
          "Allowed cadences are #{ToolDescriptions::CADENCE_LIST}.",
          allowed
        )
      end

      def self.reject_unknown_channel!(catalog, type, channel)
        return if channel.blank?

        allowed = catalog.allowed_optional_channel_keys(type)
        return if allowed.include?(channel.to_s)

        reject!(
          "invalid_channel",
          "Unknown channel. Allowed values: #{allowed.join(', ')}.",
          allowed
        )
      end

      def self.reject_unknown_cadence!(catalog, type, cadence)
        return if cadence.blank?

        allowed = catalog.allowed_cadence_keys(type)
        return if allowed.include?(cadence.to_s)

        reject!(
          "invalid_cadence",
          "Unknown cadence. Allowed values: #{allowed.join(', ')}.",
          allowed
        )
      end

      def self.reject!(code, message, allowed)
        raise RecordingStudioApi::InvalidActionInputError.new(
          message,
          details: [{ "code" => code, "allowed" => allowed }]
        )
      end
      private_class_method :write_channel!, :write_cadence!, :reject_unknown_type!,
                           :reject_unknown_channel!, :reject_unknown_cadence!, :reject!
    end
  end
end
