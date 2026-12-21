# frozen_string_literal: true

module RecordingStudioNotifications
  module Services
    class PreferenceCatalog
      def initialize(recipient:, root_recording: nil)
        @recipient = recipient
        @root_recording = root_recording
      end

      def types
        RecordingStudioNotifications.notification_types.values.select { |type| manageable?(type) }
      end

      def allowed_type_keys
        types.map { |type| type.key.to_s }
      end

      def find_type(notification_type)
        key = notification_type.to_s
        types.find { |type| type.key.to_s == key }
      end

      def allowed_channel_keys(type)
        RecordingStudioNotifications.configuration.registered_available_channels_for(type).map(&:to_s)
      end

      def allowed_optional_channel_keys(type)
        RecordingStudioNotifications.configuration.registered_optional_channels_for(type).map(&:to_s)
      end

      def allowed_cadence_keys(type)
        Array(type.allowed_cadences).map(&:to_s)
      end

      private

      def manageable?(type)
        return false if type.scope == :root && @root_recording.nil?
        return false unless visible_to_recipient?(type)

        true
      end

      def visible_to_recipient?(type)
        type.visible_to?(@recipient)
      rescue StandardError
        false
      end
    end
  end
end
