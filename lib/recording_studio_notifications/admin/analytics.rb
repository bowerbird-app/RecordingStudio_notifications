# frozen_string_literal: true

return unless defined?(RecordingStudioAdmin)

module RecordingStudioNotifications
  module Admin
    module Analytics
      PRESETS = %i[last_7_days last_30_days last_90_days].freeze
      DEFAULT_PRESET = :last_30_days
      OVER_TIME_WIDGET_KEY = "widgets.recording_studio_notifications.notifications_over_time"
      TOP_TYPES_WIDGET_KEY = "widgets.recording_studio_notifications.top_notification_types"
      READ_RATE_WIDGET_KEY = "widgets.recording_studio_notifications.read_rate"
      DELIVERIES_WIDGET_KEY = "widgets.recording_studio_notifications.deliveries_by_channel"
      ACTIVITY_SCREEN_KEY = "recording_studio_notifications_notification_activity"
      TYPES_SCREEN_KEY = "recording_studio_notifications_notification_types"
      ALL_NOTIFICATIONS_SCREEN_KEY = "recording_studio_notifications_all_notifications"
      CREATED_METRIC = "notifications.sent_over_time"
      SENT_STATUS = "delivered"
      FAILED_STATUS = "failed"

      module_function

      def preset_key(context)
        [widget_preset(context), param(context, :preset_key)].each do |candidate|
          key = candidate.to_s.to_sym
          return key if PRESETS.include?(key)
        end
        DEFAULT_PRESET
      end

      def widget_range(context)
        return fallback_range(preset_key(context)) unless context.respond_to?(:widget_time_range)

        context.widget_time_range(default_preset_key: preset_key(context)) || fallback_range(preset_key(context))
      end

      def period_label(context)
        key = preset_key(context)
        return RecordingStudioAdmin::Period.from_preset_key(key)&.label unless context.respond_to?(:widget_period_label)

        context.widget_period_label(default_preset_key: key)
      end

      def widget_link_query(context)
        return {} unless context.respond_to?(:widget_filter_params)

        context.widget_filter_params(default_preset_key: preset_key(context))
      end

      def activity_link(context, extra = {})
        screen_path(context, ACTIVITY_SCREEN_KEY, widget_link_query(context).merge(extra))
      end

      def screen_path(context, key, extra = {})
        path = context.admin_screen_path(key)
        extra.empty? ? path : "#{path}?#{extra.to_query}"
      end

      def metric_context(admin_context)
        RecordingStudioMetrics::Admin.context_from_admin(
          admin_context,
          scope: :site,
          site_authorized: true,
          timezone: admin_context.try(:timezone) || Time.zone&.tzinfo&.name
        )
      end

      def param(context, key)
        params = param_hash(context)
        params[key] || params[key.to_s]
      end

      def type_label(type)
        definition = RecordingStudioNotifications.notification_types[type]
        return definition.localized_label if definition

        Translation.fallback_text
      end

      def channel_label(channel)
        Copy.t("channels.#{channel}", default: channel.to_s.tr("_", " "))
      end

      def notifications_label
        Copy.t("admin.notification_activity.series", default: "Notifications")
      end

      def axis_label(raw)
        date = raw.is_a?(Date) ? raw : Date.iso8601(raw.to_s)
        Copy.compact_day(date)
      rescue ArgumentError, TypeError
        raw
      end

      def empty_rate
        Copy.t("admin.notification_types.empty_rate", default: "-")
      end

      def scope_options
        [
          { value: "global", label: Copy.t("admin.all_notifications.scope.global", default: "Global") },
          { value: "root", label: Copy.t("admin.all_notifications.scope.root", default: "Root") }
        ]
      end

      def split_options
        [
          { value: "type", label: Copy.t("admin.notification_activity.split.type", default: "By type") },
          { value: "channel", label: Copy.t("admin.notification_activity.split.channel", default: "By channel") },
          { value: "scope", label: Copy.t("admin.notification_activity.split.scope", default: "By scope") }
        ]
      end

      def widget_preset(context)
        context.widget_param(:preset_key) if context.respond_to?(:widget_param)
      end

      def fallback_range(key)
        period = RecordingStudioAdmin::Period.from_preset_key(key)
        period.start_date.beginning_of_day..period.end_date.end_of_day
      end

      def param_hash(context)
        return {} unless context.respond_to?(:params)

        raw = context.params
        raw = raw.to_unsafe_h if raw.respond_to?(:to_unsafe_h)
        raw.respond_to?(:[]) ? raw : {}
      end
    end
  end
end
