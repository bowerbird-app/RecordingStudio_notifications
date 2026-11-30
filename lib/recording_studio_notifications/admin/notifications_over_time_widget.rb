# frozen_string_literal: true

return unless defined?(RecordingStudioAdmin)

module RecordingStudioNotifications
  module Admin
    NotificationsOverTimeWidget = RecordingStudioAdmin::Widget.new(
      Analytics::OVER_TIME_WIDGET_KEY,
      blast_radius: :site
    ) do
      type :chart
      title { Copy.t("admin.notifications_over_time.title", default: "Notifications over time") }
      info { Copy.t("admin.notifications_over_time.info", default: "New notifications each day.") }
      chart_type :line
      chart_options { { xaxis: { tickAmount: 4, labels: { rotate: -45, hideOverlappingLabels: true } } } }
      change_good_when :up
      value { |context| Analytics.over_time_total(context) }
      change { |context| Analytics.over_time_change(context) }
      metadata { |context| { period_label: Analytics.period_label(context) } }
      series { |context| Analytics.over_time_series(context) }
      link_to { |context| Analytics.activity_link(context) }
    end
  end
end
