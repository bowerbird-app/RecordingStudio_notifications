# frozen_string_literal: true

require "active_support/time"
require_relative "cadence_period"

module RecordingStudioNotifications
  module Services
    class InboxGrouping
      Section = Struct.new(:notification_type, :groups, keyword_init: true) do
        def label
          groups.first&.notification_type_label
        end
      end

      Group = Struct.new(
        :notification_type,
        :cadence,
        :period_starts_at,
        :period_ends_at,
        :time_zone,
        :notifications,
        :id,
        keyword_init: true
      ) do
        def notification_type_label
          type = RecordingStudioNotifications.notification_types[notification_type]
          type&.localized_label || Translation.fallback_text
        end

        def individual?
          cadence == :individual
        end

        def unread_count
          notifications.count(&:unread?)
        end

        def latest_notification
          notifications.first
        end

        def period_label
          start_date = period_starts_at.to_date
          end_date = (period_ends_at - 1.second).to_date

          case cadence
          when :daily
            Copy.compact_day(start_date)
          when :monthly
            Copy.compact_month(start_date)
          else
            # rubocop:disable Style/FormatStringToken -- I18n uses %{name} tokens
            Copy.t(
              "inbox.period_range",
              start: Copy.compact_day(start_date),
              end: Copy.compact_day(end_date),
              default: "%{start} – %{end}"
            )
            # rubocop:enable Style/FormatStringToken
          end
        end

        def heading
          # rubocop:disable Style/FormatStringToken -- I18n uses %{name} tokens
          unread_text = if unread_count.positive?
                          Copy.t("inbox.unread", count: unread_count, default: "%{count} unread")
                        else
                          Copy.t("inbox.all_read", default: "All read")
                        end
          Copy.t(
            "inbox.heading",
            period: period_label,
            unread: unread_text,
            count: Copy.t("inbox.count", count: notifications.size, default: "%{count} notifications"),
            default: "%{period} · %{unread} · %{count}"
          )
          # rubocop:enable Style/FormatStringToken
        end
      end

      Identity = Struct.new(
        :notification_type,
        :cadence,
        :starts_at,
        :ends_at,
        :notification_id,
        :id,
        keyword_init: true
      )
      IdentitySource = Struct.new(:notification_type, :created_at, :id)

      def initialize(recipient:, notifications:, time_zone: nil, cadence_resolver: nil, preferences: nil)
        @recipient = recipient
        @notifications = Array(notifications)
        @time_zone = resolve_time_zone(time_zone)
        @preferences = preferences
        @cadence_resolver = cadence_resolver || method(:effective_cadence_for)
      end

      def call
        grouped_notifications = @notifications.each_with_object({}) do |notification, groups|
          type = notification_type_for(notification)
          next unless type

          cadence = @cadence_resolver.call(notification, type)
          period_starts_at, period_ends_at = period_for(notification.created_at, cadence)
          key = grouping_key(notification, cadence, period_starts_at)

          groups[key] ||= Group.new(
            notification_type: type.key,
            cadence: cadence,
            period_starts_at: period_starts_at,
            period_ends_at: period_ends_at,
            time_zone: @time_zone,
            notifications: [],
            id: group_id(type.key, cadence, period_starts_at, notification)
          )
          groups[key].notifications << notification
        end

        grouped_notifications.each_value do |group|
          group.notifications.sort_by! { |notification| [notification.created_at, notification.id.to_s] }.reverse!
        end

        grouped_notifications.values
                             .group_by(&:notification_type)
                             .map do |type, groups|
          sorted_groups = groups.sort_by { |group| [group.latest_notification.created_at, group.id] }.reverse
          Section.new(notification_type: type, groups: sorted_groups)
        end
          .sort_by { |section| [section.groups.first.latest_notification.created_at, section.notification_type.to_s] }
                             .reverse
      end

      def group_identity(notification_type:, created_at:, notification_id:)
        source = IdentitySource.new(notification_type, created_at, notification_id)
        type = notification_type_for(source)
        return unless type

        cadence = @cadence_resolver.call(source, type)
        starts_at, ends_at = period_for(created_at, cadence)
        Identity.new(
          notification_type: type.key,
          cadence: cadence,
          starts_at: starts_at,
          ends_at: ends_at,
          notification_id: notification_id,
          id: group_id(type.key, cadence, starts_at, source)
        )
      end

      private

      def effective_cadence_for(notification, type)
        key = type.respond_to?(:key) ? type.key : notification.notification_type
        @cadence_for_type ||= {}
        @cadence_for_type[key] ||= resolved_cadence_for(notification, type)
      end

      def resolved_cadence_for(notification, type)
        return :individual unless type.respond_to?(:default_cadence)
        return :individual unless RecordingStudioNotifications.configuration.rollup_delivery_enabled
        return type.required_cadence.to_sym if type.required_cadence
        return saved_cadence(notification, type) if @preferences

        Preference.cadence_for(
          recipient: @recipient,
          notification_type: notification.notification_type,
          default: type.default_cadence
        )
      end

      def saved_cadence(notification, type)
        preference = @preferences[notification.notification_type.to_s]
        preference ? preference.cadence.to_sym : type.default_cadence.to_sym
      end

      def notification_type_for(notification)
        RecordingStudioNotifications.notification_types[notification.notification_type]
      end

      def grouping_key(notification, cadence, period_starts_at)
        return [notification.notification_type, cadence, notification.id] if cadence == :individual

        [notification.notification_type, cadence, period_starts_at]
      end

      def group_id(type, cadence, period_starts_at, notification)
        suffix = cadence == :individual ? notification.id : period_starts_at.to_i
        "notification-group-#{type}-#{cadence}-#{suffix}"
      end

      def period_for(created_at, cadence)
        period = CadencePeriod.for(timestamp: created_at, cadence: cadence, time_zone: @time_zone)
        [period.starts_at, period.ends_at]
      end

      def resolve_time_zone(time_zone)
        candidate = time_zone.presence || @recipient.try(:time_zone).presence || Time.zone
        ActiveSupport::TimeZone[candidate] || Time.zone || ActiveSupport::TimeZone["UTC"]
      end
    end
  end
end
