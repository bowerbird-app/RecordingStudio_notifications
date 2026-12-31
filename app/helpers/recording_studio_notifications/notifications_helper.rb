# frozen_string_literal: true

module RecordingStudioNotifications
  module NotificationsHelper
    UNREAD_BADGE_CLASSES = [
      "absolute -left-2 -top-2 inline-flex h-4 min-w-4 shrink-0 items-center justify-center",
      "rounded-full bg-red-600 px-1 text-[10px] font-semibold leading-none text-white"
    ].join(" ").freeze

    UNREAD_DOT_CLASSES = "absolute -left-1.5 -top-1.5 h-3 w-3 rounded-full bg-red-600"

    def notifications_t(key, **)
      Copy.t(key, **)
    end

    def notifications_page_heading(slot, text)
      # flush: true stores a raw SafeBuffer. Recording Studio 7.17 keeps that
      # buffer HTML-safe, so escape here once for <title>, the h1, and og:title.
      content_for(slot, ERB::Util.html_escape(text.to_s), flush: true)
    end

    def notification_type_label(notification)
      type = notification.notification_type_definition
      return type.localized_label if type

      Translation.fallback_text
    end

    def notification_icon_for(notification)
      key = notification.respond_to?(:notification_type) ? notification.notification_type : nil
      notification_type_icon_for(key)
    end

    def notification_type_icon_for(key)
      return :bell if key.blank?

      definition = RecordingStudioNotifications.notification_types[key]
      definition&.icon || :bell
    end

    def notification_leading_icon(notification)
      notification_type_leading_icon(
        notification.respond_to?(:notification_type) ? notification.notification_type : nil,
        unread: notification.respond_to?(:unread?) && notification.unread?
      )
    end

    def notification_group_leading_icon(group)
      notification_count_badge(
        notification_type_leading_icon(group.notification_type),
        group.unread_count
      )
    end

    def notification_group_dom_id(group)
      "#{group.id}-container"
    end

    def notification_group_items_dom_id(group)
      "#{group.id}-notifications"
    end

    def notification_group_next_page_dom_id(group, page)
      "#{group.id}-next-page-#{page}"
    end

    def group_notifications_per_page
      NotificationsController::GROUP_NOTIFICATIONS_PER_PAGE
    end

    def notification_type_leading_icon(notification_type, unread: false, size: :md)
      notification_named_leading_icon(
        notification_type_icon_for(notification_type),
        unread: unread,
        size: size
      )
    end

    def notification_named_leading_icon(name, unread: false, size: :md)
      icon = render FlatPack::Shared::IconComponent.new(
        name: name.presence || :bell,
        size: size,
        class: "text-[var(--surface-muted-content-color)]"
      )
      return icon unless unread

      content_tag(:span, class: "relative inline-flex shrink-0") do
        safe_join([
                    icon,
                    content_tag(:span, "", class: UNREAD_DOT_CLASSES, aria: { hidden: true })
                  ])
      end
    end

    def notification_count_badge(icon, count)
      return icon unless count.to_i.positive?

      content_tag(:span, class: "relative inline-flex shrink-0") do
        safe_join([
                    icon,
                    content_tag(
                      :span,
                      notification_group_badge_text(count),
                      class: UNREAD_BADGE_CLASSES,
                      aria: {
                        # rubocop:disable Style/FormatStringToken -- I18n uses %{name} tokens
                        label: notifications_t(
                          "inbox.unread_aria",
                          count: count,
                          default: "%{count} unread notifications"
                        )
                        # rubocop:enable Style/FormatStringToken
                      }
                    )
                  ])
      end
    end

    def notification_group_badge_text(count)
      count > 9 ? notifications_t("inbox.overflow", default: "9+") : count.to_s
    end
  end
end
