# frozen_string_literal: true

return unless defined?(RecordingStudioAdmin)

module RecordingStudioNotifications
  module Admin
    class NotificationTypesScreen < RecordingStudioAdmin::Screen
      key Analytics::TYPES_SCREEN_KEY
      icon :bell
      blast_radius :site
      title { Copy.t("admin.notification_types.title", default: "Notification types") }
      subtitle { Copy.t("admin.notification_types.subtitle", default: "How each type is landing") }

      query { |_context| Analytics.type_rows }

      summary do
        label ->(_context) { Copy.t("admin.notification_types.summary", default: "Notifications") }
        value ->(_context) { Analytics.type_total }
        hide_change
        hide_period
      end

      table do
        title Copy.t("admin.notification_types.table", default: "Types")
        column :notification_type,
               title: Copy.t("admin.notification_types.columns.type", default: "Type"),
               sortable: false,
               value: ->(row, _context) { Analytics.type_label(row.notification_type) }
        column :total, title: Copy.t("admin.notification_types.columns.total", default: "Total"), sortable: false
        column :unread, title: Copy.t("admin.notification_types.columns.unread", default: "Unread"), sortable: false
        column :read_rate,
               title: Copy.t("admin.notification_types.columns.read_rate", default: "Read rate"),
               sortable: false
        column :failure_rate,
               title: Copy.t("admin.notification_types.columns.failure_rate", default: "Failure rate"),
               sortable: false
        column :last_sent,
               title: Copy.t("admin.notification_types.columns.last_sent", default: "Last sent"),
               sortable: false,
               value: ->(row, _context) { row.last_sent || Analytics.empty_rate }
        action :open,
               text: ->(_row) { Copy.t("admin.notification_types.open", default: "Open") },
               url: ->(row, context) { Analytics.type_screen_url(row, context) }
        paginate per_page: 50
      end
    end
  end
end
