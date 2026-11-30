# frozen_string_literal: true

return unless defined?(RecordingStudioAdmin)

module RecordingStudioNotifications
  module Admin
    module Analytics
      module_function

      def over_time_series(context)
        [{ name: notifications_label, data: created_points(context, widget_range(context)) }]
      end

      def over_time_total(context)
        series_total(over_time_series(context))
      end

      def over_time_change(context)
        range = widget_range(context)
        current = series_total([{ data: created_points(context, range) }])
        previous = series_total([{ data: created_points(context, previous_window(range)) }])
        relative_change(current, previous)
      end

      def top_types_series(context)
        counts = notification_model.where(created_at: widget_range(context)).group(:notification_type).count
        data = counts.sort_by { |type, count| [-count.to_i, type.to_s] }.first(5).map do |type, count|
          { x: type_label(type), y: count.to_i }
        end
        [{ name: Copy.t("admin.top_notification_types.series", default: "Notifications"), data: data }]
      end

      def read_rate_value(context)
        rate = read_rate_percent(widget_range(context))
        Copy.t("admin.read_rate.value", rate: rate, default: "#{rate}%")
      end

      def read_rate_change(context)
        range = widget_range(context)
        point_change(read_rate_percent(range), read_rate_percent(previous_window(range)))
      end

      def deliveries_series(context)
        counts = delivery_counts(widget_range(context))
        channels = counts.keys.map(&:first).uniq.sort
        [
          delivery_line("admin.deliveries_by_channel.sent", "Sent", channels, counts, SENT_STATUS),
          delivery_line("admin.deliveries_by_channel.failed", "Failed", channels, counts, FAILED_STATUS)
        ]
      end

      def created_points(context, range)
        return [] unless ranged?(range)

        result = RecordingStudioMetrics.execute(
          CREATED_METRIC,
          context: metric_context(context),
          interval: :day,
          start_at: range.begin,
          end_at: range.end,
          cache: false
        )
        points(result.data)
      end

      def points(rows)
        Array(rows).map { |row| { x: axis_label(row[:date] || row["date"]), y: (row[:value] || row["value"]).to_i } }
      end

      def series_total(series)
        Array(series).sum { |line| Array(line[:data]).sum { |point| point[:y].to_i } }
      end

      def relative_change(current, previous)
        return "0%" if current.to_i.zero? && previous.to_i.zero?
        return "+100%" if previous.to_i.zero?

        value = ((current - previous) / previous.to_f) * 100
        value.zero? ? "0%" : format("%+.1f%%", value).sub(".0%", "%")
      end

      def point_change(current, previous)
        format("%+d%%", current.to_i - previous.to_i)
      end

      def read_rate_percent(range)
        return 0 unless ranged?(range)

        scope = notification_model.where(created_at: range)
        total = scope.count
        return 0 if total.zero?

        unread = scope.where(read_at: nil, cleared_at: nil).count
        (((total - unread) * 100.0) / total).round
      end

      def previous_window(range)
        return unless ranged?(range)

        span = range.end - range.begin
        (range.begin - span)...range.begin
      end

      def delivery_counts(range)
        raw = delivery_model.where(status: [SENT_STATUS, FAILED_STATUS], created_at: range).group(:channel, :status).count
        raw.each_with_object({}) do |((channel, status), count), memo|
          memo[[channel.to_s, status.to_s]] = count.to_i
        end
      end

      def delivery_line(key, fallback, channels, counts, status)
        {
          name: Copy.t(key, default: fallback),
          data: channels.map { |channel| { x: channel_label(channel), y: counts[[channel.to_s, status]].to_i } }
        }
      end

      def ranged?(range)
        range.respond_to?(:begin) && range.begin && range.end
      end

      def notification_model
        RecordingStudioNotifications::Notification
      end

      def delivery_model
        RecordingStudioNotifications::Delivery
      end
    end
  end
end
