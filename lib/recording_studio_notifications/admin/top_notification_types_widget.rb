# frozen_string_literal: true

return unless defined?(RecordingStudioAdmin)

module RecordingStudioNotifications
  module Admin
    TopNotificationTypesWidget = RecordingStudioAdmin::Widget.new(
      Analytics::TOP_TYPES_WIDGET_KEY,
      blast_radius: :site
    ) do
      type :chart
      title { Copy.t("admin.top_notification_types.title", default: "Top notification types") }
      info do
        Copy.t(
          "admin.top_notification_types.info",
          default: "The five types with the most notifications in this range."
        )
      end
      chart_type :bar
      hide_metric
      hide_change
      metadata { |context| { period_label: Analytics.period_label(context) } }
      series { |context| Analytics.top_types_series(context) }
      link_to { |context| context.admin_screen_path(Analytics::TYPES_SCREEN_KEY) }
    end
  end
end
