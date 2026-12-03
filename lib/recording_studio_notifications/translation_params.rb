# frozen_string_literal: true

module RecordingStudioNotifications
  module TranslationParams
    RESERVED = Translation::RESERVED_PARAMS

    module_function

    def prepare!(title_key:, body_key:, params:)
      raise ArgumentError, "title_key is required" if title_key.to_s.strip.empty?
      raise ArgumentError, "title_key must be a full I18n key" unless Translation.key?(title_key)
      raise ArgumentError, "body_key must be a full I18n key" if body_key.present? && !Translation.key?(body_key)

      store(params)
    end

    def store(params)
      raise ArgumentError, "params must be a Hash" unless params.is_a?(Hash)

      params.each_with_object({}) do |(key, value), stored|
        name = key.to_s
        raise ArgumentError, "params key #{name} is reserved" if RESERVED.include?(name.to_sym)

        stored[name] = json_value(value, name)
      end
    end

    def json_value(value, key)
      case value
      when String
        String.new(value.to_s)
      when Numeric, TrueClass, FalseClass, NilClass
        value
      when Symbol
        value.to_s
      when Hash
        store(value)
      when Array
        value.map { |item| json_value(item, key) }
      else
        raise ArgumentError, "params #{key} must be JSON data"
      end
    end
  end
end
