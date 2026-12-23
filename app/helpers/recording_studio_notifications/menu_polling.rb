# frozen_string_literal: true

module RecordingStudioNotifications
  module MenuPolling
    include MenuSkeleton

    private

    def polling_menu_data(interval_seconds:, limit:, count_known:, unread_count:, root_id: nil)
      data = {
        controller: "recording-studio-notifications--notification-polling",
        "recording-studio-notifications--notification-polling-url-value":
          recording_studio_notifications.menu_notifications_path(format: :json),
        "recording-studio-notifications--notification-polling-interval-value": interval_seconds,
        "recording-studio-notifications--notification-polling-limit-value": limit,
        "recording-studio-notifications--notification-polling-count-known-value": (count_known ? "true" : "false"),
        "recording-studio-notifications--notification-polling-overflow-value": notification_badge_overflow
      }
      data["recording-studio-notifications--notification-polling-count-value"] = unread_count if count_known
      data["recording-studio-notifications--notification-polling-root-id-value"] = root_id if root_id.present?
      data
    end

    def notification_menu_shell(unread_count:, see_all_href:, bell_label:, limit: 5)
      rendered = render(
        partial: "recording_studio_notifications/notifications/menu_component",
        locals: {
          unread_count: unread_count,
          notifications: [],
          see_all_href: see_all_href,
          bell_label: bell_label
        }
      )
      fragment = Nokogiri::HTML::DocumentFragment.parse(rendered.to_s)
      panel = fragment.at_css("[data-controller~='flat-pack--popover'] > div")
      return rendered unless panel

      panel.inner_html = notification_menu_loading_state(limit: limit).to_s
      fragment.to_html.html_safe
    end

    def notification_menu_loading_state(limit: 5)
      return notification_menu_loading_fallback unless notification_menu_skeleton_available?

      label = Copy.t("menu.loading")
      content_tag(:div, role: "status", aria: { busy: true }, class: "max-h-96 overflow-y-auto") do
        safe_join([
                    content_tag(:span, label, class: "sr-only"),
                    notification_menu_skeleton_list(limit: limit)
                  ])
      end
    end

    def notification_menu_loading_fallback
      label = Copy.t("menu.loading")
      unless defined?(FlatPack::Spinner::Component)
        return content_tag(:div, label, role: "status", aria: { busy: true }, class: "px-4 py-6 text-center text-sm")
      end

      render(FlatPack::Stack::Component.new(align: :center, class: "px-4 py-6")) do
        render(FlatPack::Spinner::Component.new(size: :md, label: label))
      end
    end

    def notification_menu_error_state
      text = Copy.t("menu.load_error", default: "Couldn't load notifications")
      return content_tag(:p, text, class: "px-4 py-6 text-center text-sm") unless defined?(FlatPack::Stack::Component)

      render(FlatPack::Stack::Component.new(align: :center, class: "px-4 py-6")) do
        content_tag(:p, text, class: "text-sm text-(--surface-muted-content-color)")
      end
    end

    def notification_badge_overflow
      return "9+" unless defined?(FlatPack::Copy)

      FlatPack::Copy.t("notification.overflow")
    rescue StandardError
      "9+"
    end
  end
end
