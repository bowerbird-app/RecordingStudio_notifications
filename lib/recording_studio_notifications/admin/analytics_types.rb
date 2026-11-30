# frozen_string_literal: true

return unless defined?(RecordingStudioAdmin)

module RecordingStudioNotifications
  module Admin
    TypeRow = Struct.new(
      :notification_type, :total, :unread, :read_rate, :failure_rate, :last_sent,
      keyword_init: true
    )

    module Analytics
      module_function

      def type_rows
        totals = notification_model.group(:notification_type).count
        unread = notification_model.unread.group(:notification_type).count
        last_sent = notification_model.group(:notification_type).maximum(:created_at)
        deliveries = deliveries_by_type
        totals.keys.sort_by { |type| [-totals[type].to_i, type.to_s] }.map do |type|
          type_row(type, totals[type], unread[type], last_sent[type], deliveries)
        end
      end

      def type_total
        type_rows.sum(&:total)
      end

      def type_screen_url(row, context)
        screen_path(context, ALL_NOTIFICATIONS_SCREEN_KEY, notification_type: row.notification_type)
      end

      def type_row(type, total, unread_count, sent_at, deliveries)
        stats = deliveries[type.to_s] || { total: 0, failed: 0 }
        TypeRow.new(
          notification_type: type,
          total: total.to_i,
          unread: unread_count.to_i,
          read_rate: rate_label(total.to_i - unread_count.to_i, total),
          failure_rate: rate_label(stats[:failed], stats[:total]),
          last_sent: sent_at
        )
      end

      def rate_label(part, total)
        return empty_rate if total.to_i.zero?

        percent = ((part.to_f / total) * 100).round
        Copy.t("admin.notification_types.rate", rate: percent, default: "#{percent}%")
      end

      def deliveries_by_type
        table = notification_model.table_name
        raw = delivery_model.joins(:notification).group("#{table}.notification_type", :status).count
        raw.each_with_object(Hash.new { |hash, key| hash[key] = { total: 0, failed: 0 } }) do |entry, memo|
          (type, status), count = entry
          bucket = memo[type.to_s]
          bucket[:total] += count.to_i
          bucket[:failed] += count.to_i if status.to_s == FAILED_STATUS
        end
      end
    end
  end
end
