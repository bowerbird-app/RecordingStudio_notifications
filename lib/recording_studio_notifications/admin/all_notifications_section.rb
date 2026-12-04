# frozen_string_literal: true

return unless defined?(RecordingStudioAdmin)

module RecordingStudioNotifications
  module Admin
    class AllNotificationsSection < RecordingStudioAdmin::Section
      key "all_notifications"
      icon :bell
      blast_radius :site
      title { Copy.t("admin.all_notifications.title", default: "All notifications") }
      subtitle { Copy.t("admin.all_notifications.subtitle", default: "Root-scoped and global notification overview") }

      link :notifications_table,
           text: ->(_context) { Copy.t("admin.all_notifications.open_table", default: "Open notifications table") },
           url: ->(context) { context.admin_screen_path("recording_studio_notifications_all_notifications") }

      link :failed_deliveries,
           text: ->(_context) { Copy.t("admin.failed_deliveries.title", default: "Failed deliveries") },
           url: ->(context) { context.admin_screen_path(FailedDeliveriesChart::SCREEN_KEY) },
           style: :secondary

      link :notification_activity,
           text: ->(_context) { Copy.t("admin.notification_activity.title", default: "Notification activity") },
           url: ->(context) { context.admin_screen_path(Analytics::ACTIVITY_SCREEN_KEY) },
           style: :secondary

      link :notification_types,
           text: ->(_context) { Copy.t("admin.notification_types.title", default: "Notification types") },
           url: ->(context) { context.admin_screen_path(Analytics::TYPES_SCREEN_KEY) },
           style: :secondary

      link :notification_catalog,
           text: ->(_context) { Copy.t("admin.notification_catalog.title", default: "Notification catalog") },
           url: ->(context) { context.admin_screen_path(NotificationCatalogScreen.key) },
           style: :secondary

      widget Analytics::READ_RATE_WIDGET_KEY, view_variant: :compact
      widget FailedDeliveriesChart::WIDGET_KEY, view_variant: :compact
      widget Analytics::OVER_TIME_WIDGET_KEY
      widget Analytics::TOP_TYPES_WIDGET_KEY
      widget Analytics::DELIVERIES_WIDGET_KEY
    end
  end
end
