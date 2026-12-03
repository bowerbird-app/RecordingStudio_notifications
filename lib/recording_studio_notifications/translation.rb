# frozen_string_literal: true

module RecordingStudioNotifications
  class UnknownTranslation < StandardError; end

  # Resolves a full I18n key in a locale. The viewer locale is I18n.locale.
  # Channel adapters use with_recipient_locale so the recipient's locale wins.
  module Translation
    GENERIC_LABEL_KEY = "recording_studio.notifications.types.generic.label"
    GENERIC_DESCRIPTION_KEY = "recording_studio.notifications.types.generic.description"
    FALLBACK_KEY = "recording_studio.notifications.missing.text"
    FALLBACK_TEXT = "Notification"
    KEY_FORMAT = /\A[a-z0-9]+(?:[._-][a-z0-9]+)+\z/i
    SENTINEL = "\u0000rsn-missing"
    RESERVED_PARAMS = %i[scope default separator raise].freeze

    module_function

    def key?(value)
      value.to_s.strip.match?(KEY_FORMAT)
    end

    def translate(key, params = {}, locale: I18n.locale)
      locale = (locale.presence || I18n.locale).to_sym
      found = lookup(key, params, locale)
      return found if found

      default_locale = I18n.default_locale.to_sym
      if locale != default_locale
        found = lookup(key, params, default_locale)
        return found if found
      end

      report_unknown!(key)
      fallback_text(locale)
    end

    def display(key, params = {}, locale: I18n.locale)
      translate(key, params, locale: locale)
    rescue UnknownTranslation
      fallback_text(locale)
    end

    def fallback_text(locale = I18n.locale)
      text = I18n.t(FALLBACK_KEY, locale: locale, default: FALLBACK_TEXT, raise: false)
      return FALLBACK_TEXT unless text.is_a?(String)
      return FALLBACK_TEXT if text == SENTINEL || text.downcase.include?("translation missing")

      String.new(text)
    end

    def recipient_locale(recipient)
      raw = recipient.respond_to?(:locale) ? recipient.locale : nil
      text = raw.to_s.strip
      return I18n.default_locale.to_sym if text.empty?

      locale = text.to_sym
      available = Array(I18n.available_locales).map(&:to_sym)
      return locale if available.empty? || available.include?(locale)

      I18n.default_locale.to_sym
    end

    def with_recipient_locale(recipient, &)
      I18n.with_locale(recipient_locale(recipient), &)
    rescue I18n::InvalidLocale
      I18n.with_locale(I18n.default_locale, &)
    end

    def store_params(params) = TranslationParams.store(params)

    def prepare!(...) = TranslationParams.prepare!(...)

    def lookup(key, params, locale)
      normalized = key.to_s.strip
      return if normalized.empty?

      text = I18n.t(
        normalized,
        **interpolation_params(params),
        locale: locale,
        default: SENTINEL,
        raise: false
      )
      return unless text.is_a?(String)
      return if text == SENTINEL || text.downcase.include?("translation missing")

      String.new(text)
    rescue I18n::MissingInterpolationArgument, I18n::ReservedInterpolationKey
      nil
    end

    def interpolation_params(params)
      hash = params.respond_to?(:to_unsafe_h) ? params.to_unsafe_h : params.to_h
      hash.each_with_object({}) do |(key, value), safe|
        safe[key.to_sym] = plain_text(value)
      end
    end

    def plain_text(value)
      case value
      when Hash
        value.transform_values { |nested| plain_text(nested) }
      when Array
        value.map { |nested| plain_text(nested) }
      else
        String.new(value.to_s)
      end
    end

    def report_unknown!(key)
      message = "Unknown notification translation: #{key}"
      logger = rails_logger
      logger ? logger.error(message) : warn(message)
      return unless strict?

      raise UnknownTranslation, message
    end

    def rails_logger
      return unless defined?(Rails) && Rails.respond_to?(:logger)

      Rails.logger
    end

    def strict?
      env = ENV.fetch("RAILS_ENV", nil) || ENV.fetch("RACK_ENV", nil)
      return true if env.nil? || env.empty?

      %w[test development].include?(env)
    end
  end
end
