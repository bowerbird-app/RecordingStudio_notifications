# frozen_string_literal: true

return unless defined?(RecordingStudioAdmin)

module RecordingStudioNotifications
  module Admin
    module Analytics
      module_function

      def activity_table(context)
        DayRows.new(activity_rows(context))
      end

      def activity_chart(context)
        chart_series(rows_for_chart(context))
      end

      def activity_totals(context)
        range = screen_range(context)
        earlier = previous_screen_range(range)
        {
          value: scoped_notifications(context, range).count,
          previous_value: (earlier ? scoped_notifications(context, earlier).count : nil)
        }
      end

      def activity_rows(context)
        range = screen_range(context)
        fill_days(tally(scoped_notifications(context, range), context), range)
      end

      def screen_range(context)
        start_on = parse_date(param(context, :start_date))
        end_on = parse_date(param(context, :end_date))
        return bounded_range(start_on, end_on) if start_on || end_on

        period = RecordingStudioAdmin::Period.from_preset_key(preset_param(context))
        return unless period

        period.start_date.beginning_of_day..period.end_date.end_of_day
      end

      def scoped_notifications(context, range)
        relation = notification_model.all
        relation = relation.where(created_at: range) if range
        relation = apply_type(relation, param(context, :notification_type))
        relation = apply_channel(relation, param(context, :channel))
        apply_scope(relation, param(context, :scope))
      end

      def tally(relation, context)
        return tally_channels(relation, param(context, :channel)) if param(context, :split).to_s == "channel"

        split = param(context, :split).to_s
        counts = Hash.new(0)
        relation.pluck(:created_at, :notification_type, :root_recording_id).each do |created_at, type, root_id|
          counts[[created_at.to_date, series_name(split, type, root_id)]] += 1
        end
        counts.map { |(day, name), count| day_row(day, name, count) }
      end

      def tally_channels(relation, channel)
        grouped = Hash.new { |hash, key| hash[key] = {} }
        channel_pluck(relation, channel).each do |created_at, row_channel, id|
          grouped[[created_at.to_date, channel_label(row_channel)]][id] = true
        end
        grouped.map { |(day, name), ids| day_row(day, name, ids.size) }
      end

      def fill_days(rows, range)
        days = days_in(range)
        return sort_rows(rows) if days.empty?

        names = rows.map(&:series).uniq
        names = [notifications_label] if names.empty?
        sort_rows(names.flat_map { |name| days_for(name, days, rows) })
      end

      def chart_series(rows)
        return [{ name: notifications_label, data: [] }] if rows.empty?

        rows.group_by(&:series).map do |name, series_rows|
          { name: name, data: series_rows.sort_by(&:day).map { |row| { x: row.label, y: row.amount } } }
        end
      end

      def rows_for_chart(context)
        relation = context.try(:query_result).try(:relation)
        return relation.to_a if relation.is_a?(DayRows)

        activity_rows(context)
      end

      def series_name(split, type, root_id)
        case split
        when "type" then type_label(type)
        when "scope" then scope_name(root_id)
        else notifications_label
        end
      end
    end

    DayRow = Struct.new(:day, :series, :amount, :label, keyword_init: true)

    class DayRows
      def initialize(rows)
        @rows = rows
      end

      def where(*)
        self
      end

      def to_a
        @rows
      end

      def to_ary
        @rows
      end

      def count
        @rows.size
      end

      alias size count
    end
  end
end
