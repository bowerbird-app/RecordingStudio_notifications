# frozen_string_literal: true

require_relative "notification_type_registry"
require_relative "channel_registry"
require_relative "recipient_scope_registry"
require_relative "admin_root_access"

module RecordingStudioNotifications
  class Configuration
    INBOX_SCOPES = %w[all current_root].freeze

    attr_accessor :actor_resolver, :current_root_resolver, :admin_root_resolver, :allowed_url_hosts,
                  :default_channels, :deliver_later, :queue_name, :raise_on_delivery_error,
                  :polling_interval_seconds, :rollup_reservation_timeout, :rollup_delivery_enabled,
                  :unsubscribe_expires_in
    attr_reader :menu_poll_skipped_before_actions, :notification_types, :channels, :layout, :default_inbox_scope,
                :recipient_scopes, :auto_default_channels, :default_channel_overrides

    def initialize
      @actor_resolver = -> { Current.actor if defined?(Current) && Current.respond_to?(:actor) }
      @current_root_resolver = ->(controller:) { resolve_controller_root(controller) }
      @admin_root_resolver = lambda do
        RecordingStudioAccessible.admin_root if defined?(RecordingStudioAccessible) &&
                                                RecordingStudioAccessible.respond_to?(:admin_root)
      end
      @allowed_url_hosts = []
      @default_channels = [:in_app]
      @auto_default_channels = []
      @default_channel_overrides = {}
      @deliver_later = true
      @queue_name = :default
      @raise_on_delivery_error = false
      @polling_interval_seconds = 60
      @menu_poll_skipped_before_actions = [].freeze
      @rollup_reservation_timeout = 15.minutes
      @rollup_delivery_enabled = false
      @unsubscribe_expires_in = 1.year
      @default_inbox_scope = "current_root"
      @layout = nil
      @notification_types = NotificationTypeRegistry.new
      @channels = ChannelRegistry.new
      @recipient_scopes = RecipientScopeRegistry.new
      register_default_recipient_scopes
      channels.register(:in_app, Channels::InAppAdapter.new)
      notification_types.register(
        :generic,
        label_key: Translation::GENERIC_LABEL_KEY,
        description_key: Translation::GENERIC_DESCRIPTION_KEY,
        title_key: "recording_studio.notifications.types.generic.title",
        body_key: "recording_studio.notifications.types.generic.body",
        trigger_key: "recording_studio.notifications.types.generic.trigger",
        sample_params: { name: "Ada" },
        params: [:name],
        category: :system,
        default_channels: default_channels,
        available_channels: default_channels,
        scope: :optional_root
      )
    end

    def layout=(value)
      @layout = RecordingStudio::Layout.accept(value)
    end

    def default_inbox_scope=(value)
      normalized = value.to_s
      raise ArgumentError, "default_inbox_scope must be one of: all, current_root" unless INBOX_SCOPES.include?(normalized)

      @default_inbox_scope = normalized
    end

    def menu_poll_skipped_before_actions=(names)
      @menu_poll_skipped_before_actions = Array(names).map(&:to_sym).uniq.freeze
    end

    def auto_default_channels=(channels)
      @auto_default_channels = normalize_channel_list(channels)
    end

    def default_channel_overrides=(overrides)
      raise ArgumentError, "default_channel_overrides must be a Hash" unless overrides.is_a?(Hash)

      @default_channel_overrides = overrides.each_with_object({}) do |(type_key, channels), normalized|
        normalized[normalize_type_key(type_key)] = normalize_channel_list(channels)
      end
    end

    def registered_channel?(channel)
      channels.registered?(channel)
    end

    def registered_channels(list)
      normalize_channel_list(list).select { |channel| registered_channel?(channel) }
    end

    def registered_available_channels_for(type)
      registered_channels(type.available_channels)
    end

    def registered_optional_channels_for(type)
      registered_channels(type.optional_channels)
    end

    def registered_required_channels_for(type)
      registered_channels(type.required_channels)
    end

    def effective_default_channels_for(type)
      base = if default_channel_overrides.key?(type.key)
               default_channel_overrides[type.key]
             elsif type.default_channels.nil?
               default_channels
             else
               type.default_channels
             end

      selected = normalize_channel_list(base) + auto_channels_for(type) + Array(type.required_channels)
      selected.uniq.select { |channel| keep_effective_default_channel?(type, channel) }
    end

    def inbox_scope_for(requested)
      candidate = requested.to_s
      return candidate if INBOX_SCOPES.include?(candidate)

      default_inbox_scope
    end

    def to_h
      {
        allowed_url_hosts: allowed_url_hosts,
        default_channels: default_channels,
        auto_default_channels: auto_default_channels,
        default_channel_overrides: default_channel_overrides,
        deliver_later: deliver_later,
        queue_name: queue_name,
        polling_interval_seconds: polling_interval_seconds,
        menu_poll_skipped_before_actions: menu_poll_skipped_before_actions,
        rollup_reservation_timeout: rollup_reservation_timeout,
        rollup_delivery_enabled: rollup_delivery_enabled,
        unsubscribe_expires_in: unsubscribe_expires_in,
        default_inbox_scope: default_inbox_scope,
        raise_on_delivery_error: raise_on_delivery_error,
        notification_types: notification_types.keys,
        channels: channels.keys
      }
    end

    def merge!(hash)
      return unless hash.respond_to?(:each)

      hash.each do |k, v|
        key = k.to_s
        setter = "#{key}="
        public_send(setter, v) if respond_to?(setter)
      end
    end

    def resolve_actor
      actor_resolver&.call
    end

    def resolve_current_root(controller:)
      current_root_resolver&.call(controller: controller)
    end

    def resolve_admin_root
      recording = admin_root_resolver&.call
      recording.presence
    end

    private

    def register_default_recipient_scopes
      recipient_scopes.register(:admin_root) do |context|
        AdminRootAccess.recipients(context.root_recording)
      end
    end

    def auto_channels_for(type)
      available = Array(type.available_channels)
      auto_default_channels.select do |channel|
        registered_channel?(channel) && available.include?(channel)
      end
    end

    def keep_effective_default_channel?(type, channel)
      return true if Array(type.required_channels).include?(channel)
      return false unless registered_channel?(channel)

      available = type.available_channels
      available.nil? || available.include?(channel)
    end

    def normalize_channel_list(channels)
      Array(channels).filter_map do |channel|
        name = channel.to_s.strip
        name.presence&.to_sym
      end.uniq
    end

    def normalize_type_key(key)
      name = key.to_s.strip
      raise ArgumentError, "notification type is required" if name.blank?

      name.to_sym
    end

    def resolve_controller_root(controller)
      return unless controller

      %i[current_root_recording current_recording root_recording].each do |method_name|
        return controller.send(method_name) if controller.respond_to?(method_name, true)
      end

      nil
    end
  end
end
