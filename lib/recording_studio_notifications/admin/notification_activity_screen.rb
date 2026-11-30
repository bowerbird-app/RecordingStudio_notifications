# frozen_string_literal: true

return unless defined?(RecordingStudioAdmin)

module RecordingStudioNotifications
  module Admin
    class NotificationActivityScreen < RecordingStudioAdmin::Screen
      key Analytics::ACTIVITY_SCREEN_KEY
      icon :bell
      blast_radius :site
      title { Copy.t("admin.notification_activity.title", default: "Notification activity") }
      subtitle { Copy.t("admin.notification_activity.subtitle", default: "Notifications created each day") }

      query { |context| Analytics.activity_table(context) }

      filter_presentation :inline
      filter :date_range, field: :created_at, default: :last_30_days
      filter :notification_type,
             label: -> { Copy.t("admin.notification_activity.filters.type", default: "Type") },
             options: -> { RecordingStudioNotifications.notification_types.keys.map(&:to_s) }
      filter :channel,
             label: -> { Copy.t("admin.notification_activity.filters.channel", default: "Channel") },
             options: -> { RecordingStudioNotifications.channels.keys.map(&:to_s) }
      filter :scope,
             label: -> { Copy.t("admin.notification_activity.filters.scope", default: "Scope") },
             options: -> { Analytics.scope_options }
      filter :split,
             label: -> { Copy.t("admin.notification_activity.filters.split", default: "Split") },
             all_label: -> { Copy.t("admin.notification_activity.split.all", default: "All together") },
             options: -> { Analytics.split_options }

      summary do
        label ->(_context) { Copy.t("admin.notification_activity.summary", default: "Notifications") }
        value ->(context) { Analytics.activity_totals(context)[:value] }
        previous_value ->(context) { Analytics.activity_totals(context)[:previous_value] }
        period_label(&:period_label)
        change_good_when :up
      end

      chart do
        title { Copy.t("admin.notification_activity.title", default: "Notification activity") }
        type :line
        series { |context| Analytics.activity_chart(context) }
      end

      table do
        title Copy.t("admin.notification_activity.table", default: "Daily counts")
        hide_count
        column :day,
               title: Copy.t("admin.notification_activity.columns.day", default: "Day"),
               sortable: false,
               value: ->(row, _context) { row.label }
        column :series,
               title: Copy.t("admin.notification_activity.columns.series", default: "Series"),
               sortable: false
        column :count,
               title: Copy.t("admin.notification_activity.columns.count", default: "Count"),
               sortable: false,
               value: ->(row, _context) { row.amount }
        paginate per_page: 50
      end
    end
  end
end
