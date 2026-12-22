# frozen_string_literal: true

require "active_model"
require_relative "translation"
require_relative "registered_copy"

module RecordingStudioNotifications
  NotificationType = Struct.new(
    :key,
    :label_key,
    :category,
    :description_key,
    :icon,
    :default_channels,
    :required_channels,
    :available_channels,
    :allowed_cadences,
    :default_cadence,
    :required_cadence,
    :scope,
    :audience,
    :creation_action,
    :visible_to,
    :inbox,
    :channel_options,
    :title_key,
    :body_key,
    :trigger_key,
    :sample_params,
    :params,
    keyword_init: true
  ) do
    def optional_channels
      Array(available_channels) - required_channels
    end

    def visible_to?(recipient)
      return false if admin? && !AdminRootAccess.viewable?(recipient)
      return true if visible_to.nil?

      visible_to.call(recipient)
    end

    def admin?
      audience == :admin
    end

    def user?
      audience == :user
    end

    def localized_label(locale: I18n.locale)
      Translation.display(label_key, {}, locale: locale)
    end

    def localized_description(locale: I18n.locale)
      return if description_key.nil? || description_key.empty?

      Translation.display(description_key, {}, locale: locale)
    end

    def missing_translation_keys(locale)
      [title_key, body_key, trigger_key].filter_map do |key|
        next if key.nil? || key.empty?
        next if RegisteredCopy.key_in_locale?(key, locale)

        key
      end
    end
  end

  class NotificationTypeRegistry
    CADENCES = %i[individual daily every_other_day weekly biweekly monthly].freeze
    SCOPES = %i[global root optional_root].freeze
    AUDIENCES = %i[user admin].freeze

    def initialize
      @types = {}
      @mutex = Mutex.new
    end

    def register(key, label_key:, description_key: nil, **options)
      metadata = build_notification_type(key, label_key, description_key, parse_register_options!(options))
      @mutex.synchronize { @types[metadata.key] = metadata }
      metadata
    end

    def fetch(key)
      @mutex.synchronize { @types.fetch(normalize_key!(key)) }
    end

    def [](key)
      @mutex.synchronize { @types[normalize_key!(key)] }
    end

    def registered?(key)
      @mutex.synchronize { @types.key?(normalize_key!(key)) }
    rescue ArgumentError
      false
    end

    def keys
      @mutex.synchronize { @types.keys.sort_by(&:to_s) }
    end

    def values
      @mutex.synchronize { @types.values.sort_by { |type| type.key.to_s } }
    end

    def for_audience(audience)
      normalized = normalize_allowed!(audience, AUDIENCES, "audience")
      values.select { |type| type.audience == normalized }
    end

    def clear!
      @mutex.synchronize { @types.clear }
    end

    private

    def parse_register_options!(options)
      parsed = {
        icon: options.delete(:icon),
        default_channels: options.delete(:default_channels),
        required_channels: options.delete(:required_channels) { [] },
        available_channels: options.delete(:available_channels),
        scope: options.delete(:scope) { :optional_root },
        audience: options.delete(:audience) { :user },
        category: options.delete(:category) { :general },
        creation_action: options.delete(:creation_action),
        allowed_cadences: options.delete(:allowed_cadences) { [:individual] },
        default_cadence: options.delete(:default_cadence) { :individual },
        required_cadence: options.delete(:required_cadence),
        visible_to: options.delete(:visible_to),
        inbox: options.delete(:inbox) { true },
        channel_options: options.delete(:channel_options),
        title_key: options.delete(:title_key),
        body_key: options.delete(:body_key),
        trigger_key: options.delete(:trigger_key),
        sample_params: options.delete(:sample_params),
        params_given: options.key?(:params),
        params: options.delete(:params)
      }
      raise ArgumentError, "unknown register option: #{options.keys.join(', ')}" if options.any?

      parsed
    end

    def build_notification_type(key, label_key, description_key, parsed)
      normalized_key = normalize_key!(key)
      normalized_required = normalize_channels(parsed[:required_channels])
      default_channels_provided = !parsed[:default_channels].nil?
      normalized_default = default_channels_provided ? normalize_channels(parsed[:default_channels]) : nil
      available_source = if parsed[:available_channels].nil?
                           default_available_channels(normalized_default, normalized_required)
                         else
                           parsed[:available_channels]
                         end
      normalized_available = available_source.nil? ? nil : normalize_channels(available_source)
      normalized_allowed_cadences = normalize_cadences!(parsed[:allowed_cadences])
      normalized_default_cadence = normalize_cadence!(parsed[:default_cadence])
      normalized_required_cadence = parsed[:required_cadence].nil? ? nil : normalize_cadence!(parsed[:required_cadence])
      validate_cadences!(normalized_allowed_cadences, normalized_default_cadence, normalized_required_cadence)
      validate_required_channels!(normalized_required, normalized_available)
      inbox = normalize_inbox!(parsed[:inbox])
      validate_inbox!(inbox, normalized_required)
      channel_options = normalize_channel_options!(parsed[:channel_options])
      validate_channel_options!(channel_options, normalized_available)

      NotificationType.new(
        key: normalized_key,
        default_channels: normalized_default,
        required_channels: normalized_required,
        available_channels: normalized_available,
        allowed_cadences: normalized_allowed_cadences,
        default_cadence: normalized_default_cadence,
        required_cadence: normalized_required_cadence,
        inbox: inbox,
        channel_options: channel_options,
        **type_copy_and_routing(label_key, description_key, parsed),
        **catalog_fields(parsed)
      ).freeze
    end

    def type_copy_and_routing(label_key, description_key, parsed)
      {
        label_key: normalize_translation_key!(label_key, name: "label_key"),
        category: normalize_category(parsed[:category]),
        description_key: normalize_translation_key!(description_key, name: "description_key", required: false),
        icon: normalize_icon(parsed[:icon]),
        scope: normalize_allowed!(parsed[:scope], SCOPES, "scope"),
        audience: normalize_allowed!(parsed[:audience], AUDIENCES, "audience"),
        creation_action: parsed[:creation_action]&.to_sym,
        visible_to: normalize_visible_to!(parsed[:visible_to])
      }
    end

    def catalog_fields(parsed)
      keys = translation_keys(parsed)
      names = normalize_params!(parsed[:params], given: parsed[:params_given])
      sample_params = normalize_sample_params!(parsed[:sample_params])
      ensure_sample_covers!(names, sample_params)
      keys.merge(sample_params: sample_params, params: names)
    end

    def translation_keys(parsed)
      {
        title_key: normalize_translation_key!(parsed[:title_key], name: "title_key"),
        body_key: normalize_translation_key!(parsed[:body_key], name: "body_key"),
        trigger_key: normalize_translation_key!(parsed[:trigger_key], name: "trigger_key")
      }
    end

    def normalize_params!(params, given:)
      raise ArgumentError, "params is required" unless given && !params.nil?
      raise ArgumentError, "params must be an Array" unless params.is_a?(Array)

      names = params.map { |name| normalize_param_name!(name) }
      raise ArgumentError, "params has duplicates" if names.uniq.size != names.size

      names.freeze
    end

    def normalize_param_name!(name)
      text = name.to_s.strip
      raise ArgumentError, "param name is required" if text.empty?
      raise ArgumentError, "param name #{text.inspect} is invalid" unless text.match?(/\A[A-Za-z_][A-Za-z0-9_]*\z/)

      text.to_sym
    end

    def ensure_sample_covers!(names, sample_params)
      missing = names.reject { |name| sample_params.key?(name) }
      return if missing.empty?

      raise ArgumentError, "sample_params is missing #{missing.join(', ')}"
    end

    def normalize_sample_params!(sample_params)
      return {}.freeze if sample_params.nil?
      raise ArgumentError, "sample_params must be a Hash" unless sample_params.is_a?(Hash)

      frozen_copy(sample_params)
    end

    def validate_channel_options!(channel_options, available_channels)
      available = Array(available_channels)
      channel_options.each_key do |channel|
        next if available.include?(channel)

        raise ArgumentError, "channel_options channel #{channel.inspect} must be available"
      end
    end

    def normalize_channel_options!(channel_options)
      return {}.freeze if channel_options.nil?
      raise ArgumentError, "channel_options must be a Hash" unless channel_options.is_a?(Hash)

      channel_options.each_with_object({}) do |(channel, options_for_channel), normalized|
        name = channel.to_s.strip
        raise ArgumentError, "channel_options channel is required" if name.empty?
        raise ArgumentError, "channel_options for #{name} must be a Hash" unless options_for_channel.is_a?(Hash)

        normalized[name.to_sym] = frozen_copy(options_for_channel)
      end.freeze
    end

    def frozen_copy(value)
      case value
      when Hash
        value.each_with_object({}) do |(key, nested), copy|
          copy[key.to_s.to_sym] = frozen_copy(nested)
        end.freeze
      when Array
        value.map { |nested| frozen_copy(nested) }.freeze
      else
        value
      end
    end

    def normalize_inbox!(inbox)
      return true if inbox.nil?

      ActiveModel::Type::Boolean.new.cast(inbox)
    end

    def validate_inbox!(inbox, required_channels)
      return if inbox
      return unless required_channels.include?(:in_app)

      raise ArgumentError, "inbox cannot be false when in_app is a required channel"
    end

    def validate_cadences!(allowed_cadences, default_cadence, required_cadence)
      raise ArgumentError, "default cadence #{default_cadence.inspect} must be allowed" unless allowed_cadences.include?(default_cadence)

      return unless required_cadence
      return if allowed_cadences.include?(required_cadence)

      raise ArgumentError, "required cadence #{required_cadence.inspect} must be allowed"
    end

    def validate_required_channels!(required_channels, available_channels)
      required_channels.each do |channel|
        raise ArgumentError, "required channel #{channel.inspect} must be available" unless available_channels.include?(channel)
      end
    end

    def default_available_channels(default_channels, required_channels)
      return nil if default_channels.nil? && required_channels.empty?

      Array(default_channels) + required_channels
    end

    def normalize_channels(channels)
      Array(channels).map { |channel| normalize_key!(channel) }.uniq
    end

    def normalize_icon(icon)
      icon.to_s.strip.presence&.to_sym || :bell
    end

    def normalize_category(category)
      normalize_key!(category || :general)
    end

    def normalize_allowed!(value, allowed, name)
      normalized = normalize_key!(value)
      return normalized if allowed.include?(normalized)

      raise ArgumentError, "#{name} must be one of: #{allowed.join(', ')}"
    end

    def normalize_cadences!(cadences)
      normalized = Array(cadences).map { |cadence| normalize_cadence!(cadence) }.uniq
      raise ArgumentError, "allowed cadences cannot be empty" if normalized.empty?

      normalized
    end

    def normalize_cadence!(cadence)
      normalized = normalize_key!(cadence)
      return normalized if CADENCES.include?(normalized)

      raise ArgumentError, "cadence must be one of: #{CADENCES.join(', ')}"
    end

    def normalize_translation_key!(key, name:, required: true)
      normalized = key.to_s.strip
      return nil if normalized.empty? && !required
      raise ArgumentError, "#{name} is required" if normalized.empty?
      raise ArgumentError, "#{name} must be a full I18n key" unless Translation.key?(normalized)

      normalized
    end

    def normalize_key!(key)
      normalized = key.to_s.strip
      raise ArgumentError, "notification type is required" if normalized.blank?

      normalized.to_sym
    end

    def normalize_visible_to!(visible_to)
      return nil if visible_to.nil?
      return visible_to if visible_to.respond_to?(:call)

      raise ArgumentError, "visible_to must be a proc"
    end
  end
end
