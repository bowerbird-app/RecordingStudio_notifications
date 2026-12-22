# frozen_string_literal: true

require "recording_studio_notifications/version"
require "recording_studio_notifications/translation"
require "recording_studio_notifications/translation_params"
require "recording_studio_notifications/registered_copy"
require "recording_studio_notifications/notification_url"
require "recording_studio_notifications/copy"
require "recording_studio_notifications/engine"
require "recording_studio_notifications/admin_root_access"
require "recording_studio_notifications/configuration"
require "recording_studio_notifications/notification_type_registry"
require "recording_studio_notifications/channel_registry"
require "recording_studio_notifications/url_safety"
require "recording_studio_notifications/menu_payload"
require "recording_studio_notifications/services/notify"
require "recording_studio_notifications/services/fan_out"
require "recording_studio_notifications/fan_out_methods"
require "recording_studio_notifications/services/cadence_period"
require "recording_studio_notifications/services/inbox_grouping"
require "recording_studio_notifications/menu_poll_constraint"
require "recording_studio_notifications/services/inbox_scope"
require "recording_studio_notifications/services/menu_poll_freshness"
require "recording_studio_notifications/services/inbox_window"
require "recording_studio_notifications/services/root_resolver"
require "recording_studio_notifications/services/notification_authorization"
require "recording_studio_notifications/services/preference_catalog"
require "recording_studio_notifications/delivery_payload_registry"
require "recording_studio_notifications/reply_handler_registry"
require "recording_studio_notifications/reply_result"
require "recording_studio_notifications/reply_target"
require "recording_studio_notifications/reply_methods"
require "recording_studio_notifications/services/handle_reply"
require "recording_studio_notifications/metrics"
require "recording_studio_notifications/api"
require "recording_studio_notifications/mcp_copy"

if defined?(RecordingStudioAdmin)
  require "recording_studio_notifications/admin/analytics"
  require "recording_studio_notifications/admin/analytics_counts"
  require "recording_studio_notifications/admin/analytics_activity"
  require "recording_studio_notifications/admin/analytics_activity_support"
  require "recording_studio_notifications/admin/analytics_types"
  require "recording_studio_notifications/admin/failed_deliveries_chart"
  require "recording_studio_notifications/admin/failed_deliveries_screen_chart"
  require "recording_studio_notifications/admin/failed_deliveries_widget"
  require "recording_studio_notifications/admin/failed_deliveries_screen"
  require "recording_studio_notifications/admin/notifications_over_time_widget"
  require "recording_studio_notifications/admin/top_notification_types_widget"
  require "recording_studio_notifications/admin/read_rate_widget"
  require "recording_studio_notifications/admin/deliveries_by_channel_widget"
  require "recording_studio_notifications/admin/notification_activity_screen"
  require "recording_studio_notifications/admin/notification_types_screen"
  require "recording_studio_notifications/admin/notification_catalog_screen"
  require "recording_studio_notifications/admin/all_notifications_screen"
  require "recording_studio_notifications/admin/all_notifications_section"
end

module RecordingStudioNotifications
  class << self
    def configuration
      @configuration ||= Configuration.new
    end

    def configure
      yield(configuration) if block_given?
    end

    def reset_configuration!
      @configuration = Configuration.new
    end

    def notification_types
      configuration.notification_types
    end

    def channels
      configuration.channels
    end

    def register_notification_type(...)
      notification_types.register(...)
    end

    def register_channel(...)
      channels.register(...)
    end

    def notify(**attributes)
      Services::Notify.call(**attributes)
    end

    def with_recipient_locale(...) = Translation.with_recipient_locale(...)

    def notify_each(recipients:, **attributes)
      Array(recipients).map { |recipient| notify(recipient: recipient, **attributes) }
    end

    include FanOutMethods
    include ReplyMethods

    def unsubscribe_purpose(notification_type, channel)
      "recording_studio_notifications.unsubscribe.#{notification_type.to_s.strip}.#{channel.to_s.strip}"
    end

    def unsubscribe_token(recipient:, notification_type:, channel:)
      recipient.to_sgid(
        for: unsubscribe_purpose(notification_type, channel),
        expires_in: configuration.unsubscribe_expires_in
      ).to_s
    end

    include NotificationUrl

    def unsubscribe_url(recipient:, notification_type:, channel:)
      mounted_notification_routes.unsubscribe_url(
        notification_type.to_s,
        channel.to_s,
        token: unsubscribe_token(recipient:, notification_type:, channel:),
        **absolute_url_options
      )
    end

    def list_unsubscribe_headers(recipient:, notification_type:, channel:)
      url = unsubscribe_url(recipient:, notification_type:, channel:)
      {
        "List-Unsubscribe" => "<#{url}>",
        "List-Unsubscribe-Post" => "List-Unsubscribe=One-Click"
      }
    end

    def delivery_payload_resolvers
      @delivery_payload_resolvers ||= DeliveryPayloadRegistry.new
    end

    def register_delivery_payload_resolver(type, &)
      delivery_payload_resolvers.register(type, &)
    end

    def delivery_payload_for(notification:, delivery:)
      resolved = delivery_payload_resolvers.resolve(notification: notification, delivery: delivery)
      return persisted_delivery_payload(notification) if resolved.nil?

      normalize_delivery_payload(resolved)
    rescue StandardError
      raise DeliveryPayloadError, "delivery payload resolution failed"
    end

    private

    def persisted_delivery_payload(notification)
      recipient = notification.respond_to?(:recipient) ? notification.recipient : nil
      Translation.with_recipient_locale(recipient) do
        DeliveryPayload.new(title: notification.title, body: notification.body, url: notification.url)
      end
    end

    def mounted_notification_routes
      Engine.routes.url_helpers
    end

    def absolute_url_options
      routes = Rails.application.routes.default_url_options || {}
      mailer = Rails.application.config.action_mailer.default_url_options || {}
      routes.merge(mailer).symbolize_keys
    end

    def normalize_delivery_payload(value)
      case value
      when DeliveryPayload
        value
      when Hash
        DeliveryPayload.new(
          title: value[:title] || value["title"],
          body: value[:body] || value["body"],
          url: value[:url] || value["url"]
        )
      else
        raise DeliveryPayloadError, "delivery payload resolution failed"
      end
    end
  end
end
