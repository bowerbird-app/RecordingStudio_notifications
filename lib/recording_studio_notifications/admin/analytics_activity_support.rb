# frozen_string_literal: true

return unless defined?(RecordingStudioAdmin)

module RecordingStudioNotifications
  module Admin
    module Analytics
      module_function

      def scope_name(root_id)
        key = root_id.nil? ? "global" : "root"
        fallback = key == "root" ? "Root" : "Global"
        Copy.t("admin.all_notifications.scope.#{key}", default: fallback)
      end

      def apply_type(relation, type)
        type.blank? ? relation : relation.where(notification_type: type.to_s)
      end

      def apply_channel(relation, channel)
        return relation if channel.blank?

        ids = delivery_model.where(channel: channel.to_s).select(:notification_id)
        relation.where(id: ids)
      end

      def apply_scope(relation, scope)
        case scope.to_s
        when "global" then relation.where(root_recording_id: nil)
        when "root" then relation.where.not(root_recording_id: nil)
        else relation
        end
      end

      def channel_pluck(relation, channel)
        notification = notification_model.table_name
        delivery = delivery_model.table_name
        scope = relation.joins(:deliveries)
        scope = scope.where(delivery => { channel: channel.to_s }) if channel.present?
        scope.pluck("#{notification}.created_at", "#{delivery}.channel", "#{notification}.id")
      end

      def days_for(name, days, rows)
        counts = rows.each_with_object({}) { |row, memo| memo[row.day] = row.amount if row.series == name }
        days.map { |day| day_row(day, name, counts[day].to_i) }
      end

      def days_in(range)
        return [] unless ranged?(range)

        (range.begin.to_date..range.end.to_date).to_a
      end

      def sort_rows(rows)
        rows.sort_by { |row| [-row.day.jd, row.series.to_s] }
      end

      def day_row(day, name, amount)
        DayRow.new(day: day, series: name, amount: amount, label: Copy.l(day, format: "%b %-d, %Y"))
      end

      def previous_screen_range(range)
        return unless ranged?(range)

        start_on = range.begin.to_date
        finish_on = range.end.to_date
        span = (finish_on - start_on).to_i + 1
        previous_end = start_on - 1
        (previous_end - (span - 1)).beginning_of_day..previous_end.end_of_day
      end

      def preset_param(context)
        raw = param(context, :date_range_preset)
        raw.nil? ? DEFAULT_PRESET.to_s : raw.to_s
      end

      def bounded_range(start_on, end_on)
        start_time = start_on&.beginning_of_day
        end_time = end_on&.end_of_day
        return (start_time..) if end_time.nil?
        return (..end_time) if start_time.nil?

        start_time..end_time
      end

      def parse_date(value)
        return value if value.is_a?(Date)
        return if value.blank?

        Date.iso8601(value.to_s)
      rescue ArgumentError
        nil
      end
    end
  end
end
