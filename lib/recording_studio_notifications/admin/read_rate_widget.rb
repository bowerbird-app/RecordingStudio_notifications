# frozen_string_literal: true

return unless defined?(RecordingStudioAdmin)

module RecordingStudioNotifications
  module Admin
    ReadRateWidget = RecordingStudioAdmin::Widget.new(
      Analytics::READ_RATE_WIDGET_KEY,
      blast_radius: :site
    ) do
      type :number
      title { Copy.t("admin.read_rate.title", default: "Read rate") }
      info do
        Copy.t(
          "admin.read_rate.info",
          default: "Share of notifications in this range that someone has read, next to the previous stretch."
        )
      end
      change_good_when :up
      value { |context| Analytics.read_rate_value(context) }
      change { |context| Analytics.read_rate_change(context) }
      metadata { |context| { period_label: Analytics.period_label(context) } }
      link_to { |context| Analytics.activity_link(context) }
    end
  end
end
