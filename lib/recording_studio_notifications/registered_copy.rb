# frozen_string_literal: true

require_relative "translation"

module RecordingStudioNotifications
  # Title, body, and params for a send come from the registered type.
  module RegisteredCopy
    OMITTED = Object.new
    RETIRED = %i[title_key body_key].freeze

    module_function

    def reject_caller_keys!(attributes)
      RETIRED.each do |key|
        reject_caller_key!(key, attributes[key]) if attributes.key?(key)
      end
    end

    def reject_caller_key!(key, value)
      return if value.equal?(OMITTED)

      raise ArgumentError, retired_message(key)
    end

    def retired_message(key)
      "#{key}: is registered on the notification type. Remove it from notify, notify_each, and notify_fan_out. See the v0.25 migration notes."
    end

    def resolve!(notification_type:, params: {})
      type = RecordingStudioNotifications.notification_types[notification_type]
      raise ArgumentError, "notification_type is not registered" unless type

      stored = Translation.prepare!(title_key: type.title_key, body_key: type.body_key, params: params || {})
      check_params!(type, stored)
      { title_key: type.title_key, body_key: type.body_key, params: stored }
    end

    def key_in_locale?(key, locale)
      text = I18n.t(key.to_s, locale: locale.to_sym, default: Translation::SENTINEL, fallback: false, raise: false)
      text.is_a?(String) && text != Translation::SENTINEL && !text.downcase.include?("translation missing")
    rescue I18n::MissingInterpolationArgument
      true
    end

    def check_params!(type, stored)
      declared = type.params.map(&:to_s)
      given = stored.keys
      missing = declared - given
      raise ArgumentError, "params is missing #{missing.join(', ')}" if missing.any?

      unknown = given - declared
      return if unknown.empty?

      raise ArgumentError, "unknown param #{unknown.join(', ')}"
    end
  end
end
