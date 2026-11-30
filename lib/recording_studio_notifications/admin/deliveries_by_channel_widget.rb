# frozen_string_literal: true

return unless defined?(RecordingStudioAdmin)

module RecordingStudioNotifications
  module Admin
    DeliveriesByChannelWidget = RecordingStudioAdmin::Widget.new(
      Analytics::DELIVERIES_WIDGET_KEY,
      blast_radius: :site
    ) do
      type :chart
      title { Copy.t("admin.deliveries_by_channel.title", default: "Deliveries by channel") }
      info do
        Copy.t(
          "admin.deliveries_by_channel.info",
          default: "Delivered sends next to ones that failed, for each channel."
        )
      end
      chart_type :bar
      hide_metric
      hide_change
      metadata { |context| { period_label: Analytics.period_label(context) } }
      series { |context| Analytics.deliveries_series(context) }
      link_to { |context| Analytics.activity_link(context, split: "channel") }
    end
  end
end
