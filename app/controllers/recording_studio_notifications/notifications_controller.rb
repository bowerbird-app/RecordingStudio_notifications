# frozen_string_literal: true

require "recording_studio_notifications/services/inbox_grouping"

module RecordingStudioNotifications
  class NotificationsController < ApplicationController
    PER_PAGE = 25
    GROUP_NOTIFICATIONS_PER_PAGE = 20

    before_action :set_recipient
    before_action :set_notification, only: %i[show open mark_read mark_unread archive unarchive]
    before_action :require_inbox_notification, only: %i[show mark_read mark_unread archive unarchive]

    def index
      return unless authorize_notifications!(recipient: @recipient)

      prepare_inbox

      respond_to do |format|
        format.html
        format.turbo_stream
      end
    end

    def menu
      return unless authorize_notifications!(recipient: @recipient)

      # Keep menu results aligned with inbox filtering: current root + rootless.
      @inbox_scope = notifications_inbox_scope
      @current_root_recording = current_notifications_root_recording

      relation = scoped_notifications
      if ActiveModel::Type::Boolean.new.cast(params[:count_only])
        return render json: { unread_count: Services::InboxScope.visible_unread_count(relation) { visible_notification?(_1) } }
      end

      window = inbox_window(relation, limit: (limit = normalized_menu_limit), offset: 0)
      ordered = grouped_notification_sections(window.rows).flat_map(&:groups).sort_by { |item| [item.latest_notification.created_at, item.id] }.reverse
      payload = ordered.first(limit).map { |group| menu_group_payload(group) }

      render json: {
        unread_count: window.unread_count,
        notifications: payload,
        polling_interval_seconds: RecordingStudioNotifications.configuration.polling_interval_seconds,
        menu_html: render_to_string(
          partial: "recording_studio_notifications/notifications/menu_component",
          formats: [:html],
          locals: {
            unread_count: window.unread_count,
            notifications: payload,
            see_all_href: notifications_path,
            bell_label: Copy.t("menu.title", default: "Notifications"),
            empty_text: Copy.t("menu.empty", default: "No recent notifications")
          }
        )
      }
    end

    def group_page
      return unless authorize_notifications!(recipient: @recipient)

      @inbox_scope = notifications_inbox_scope
      @current_root_recording = current_notifications_root_recording
      @group_page = current_group_page
      offset = (@group_page - 1) * GROUP_NOTIFICATIONS_PER_PAGE
      if Services::InboxScope.authorized_root_recording_ids_supported?
        found = Services::InboxWindow.group_page(
          scoped_notifications,
          recipient: @recipient,
          group_id: params[:group_id],
          limit: GROUP_NOTIFICATIONS_PER_PAGE,
          offset: offset
        )
        return head :not_found unless found

        @group = found.group
        @group_notifications = found.rows
        @has_next_group_page = found.more
      else
        @group = visible_notification_group(params[:group_id])
        return head :not_found unless @group

        @group_notifications = @group.notifications.slice(offset, GROUP_NOTIFICATIONS_PER_PAGE) || []
        @has_next_group_page = @group.notifications.size > offset + @group_notifications.size
      end

      respond_to do |format|
        format.html
        format.turbo_stream { head :not_acceptable }
      end
    end

    def show
      return unless authorize_notifications!(recipient: @recipient, notification: @notification)
      return if visible_notification?(@notification)

      head :forbidden
    end

    def open
      return unless authorize_notifications!(recipient: @recipient, notification: @notification)
      return head :forbidden unless visible_notification?(@notification)

      @notification.mark_read! if @notification.unread?
      switch_current_root_for_open

      destination = @notification.url.presence || notification_path(@notification)
      destination = notification_path(@notification) unless UrlSafety.safe?(destination)
      redirect_to destination, allow_other_host: true
    end

    def mark_read
      return unless authorize_notifications!(recipient: @recipient, notification: @notification)
      return head :forbidden unless visible_notification?(@notification)

      @notification.mark_read!
      redirect_back fallback_location: notification_path(@notification),
                    notice: Copy.t("flashes.marked_read", default: "Notification marked read.")
    end

    def mark_unread
      return unless authorize_notifications!(recipient: @recipient, notification: @notification)
      return head :forbidden unless visible_notification?(@notification)

      @notification.mark_unread!
      redirect_back fallback_location: notification_path(@notification),
                    notice: Copy.t("flashes.marked_unread", default: "Notification marked unread.")
    end

    def clear_all
      return unless authorize_notifications!(recipient: @recipient)

      prepare_inbox
      clear_visible_unread!

      respond_to do |format|
        format.html do
          redirect_back fallback_location: notifications_path,
                        notice: Copy.t("flashes.cleared", default: "Unread notifications cleared."),
                        status: :see_other
        end
        format.turbo_stream do
          prepare_inbox
        end
      end
    end

    def archive
      return unless authorize_notifications!(recipient: @recipient, notification: @notification)
      return head :forbidden unless visible_notification?(@notification)

      @notification.archive!
      redirect_back fallback_location: notification_path(@notification),
                    notice: Copy.t("flashes.archived", default: "Notification archived.")
    end

    def unarchive
      return unless authorize_notifications!(recipient: @recipient, notification: @notification)
      return head :forbidden unless visible_notification?(@notification)

      @notification.unarchive!
      redirect_back fallback_location: notification_path(@notification),
                    notice: Copy.t("flashes.unarchived", default: "Notification unarchived.")
    end

    private

    def set_recipient
      @recipient = current_notifications_actor
      head :unauthorized unless @recipient
    end

    def set_notification
      @notification = Notification.for_recipient(@recipient).find(params[:id])
    end

    def require_inbox_notification
      head :not_found unless @notification.inbox?
    end

    def scoped_notifications
      Services::InboxScope.relation(
        recipient: @recipient,
        actor: current_notifications_actor,
        root_recording: @current_root_recording,
        inbox_scope: @inbox_scope
      )
    end

    def prepare_inbox
      @inbox_scope = notifications_inbox_scope
      @current_root_recording = current_notifications_root_recording
      @page = current_page
      window = inbox_window(scoped_notifications, limit: PER_PAGE, offset: (@page - 1) * PER_PAGE)
      @visible_notifications = window.rows
      @has_unread_notifications = window.unread_count.positive?
      @notification_sections = grouped_notification_sections(window.rows)
      @has_next_page = window.more
    end

    def visible_notifications(notifications)
      Services::InboxScope.rows(notifications) { |notification| visible_notification?(notification) }
    end

    def clear_visible_unread!
      Services::InboxScope.clear_visible_unread!(scoped_notifications) do |notification|
        visible_notification?(notification)
      end
    end

    def inbox_window(relation, limit:, offset:)
      Services::InboxWindow.page(relation, recipient: @recipient, limit:, offset:) do |notification|
        visible_notification?(notification)
      end
    end

    def visible_notification?(notification)
      Services::NotificationAuthorization.visible_notification?(
        actor: current_notifications_actor,
        notification: notification,
        controller: self
      )
    end

    # Keep notification list filtering separate from root-switch scope selection.
    # An allowlisted inbox_scope param wins. Anything else uses the config default.
    def notifications_inbox_scope
      RecordingStudioNotifications.configuration.inbox_scope_for(params[:inbox_scope])
    end

    def normalized_menu_limit
      requested_limit = params[:limit].to_i
      return 5 if requested_limit <= 0

      [requested_limit, 25].min
    end

    def current_page
      page = params[:page].to_i
      page.positive? ? page : 1
    end

    def current_group_page
      page = params[:page].to_i
      page.positive? ? page : 1
    end

    def menu_notification_payload(notification)
      MenuPayload.serialize(
        notification: notification,
        href: open_notification_path(notification)
      )
    end

    def menu_group_payload(group)
      return menu_notification_payload(group.latest_notification) if group.individual?

      menu_notification_payload(group.latest_notification).merge(
        title: group.notification_type_label,
        body: group.period_label,
        href: nil,
        unread: group.unread_count.positive?,
        rollup: true,
        children: group.notifications.map { |notification| menu_notification_payload(notification) }
      )
    end

    def grouped_notification_sections(notifications)
      Services::InboxGrouping.new(recipient: @recipient, notifications: notifications).call
    end

    def visible_notification_group(group_id)
      return if group_id.blank?

      visible = visible_notifications(scoped_notifications)
      grouped_notification_sections(visible).flat_map(&:groups).find { |group| group.id == group_id }
    end

    def notification_group_dom_id(group)
      "#{group.id}-container"
    end

    def switch_current_root_for_open
      return unless defined?(::RecordingStudio::RootSwitchable)
      return unless ::RecordingStudio::RootSwitchable.respond_to?(:switch_root)

      target_id = @notification.root_recording_id
      return if target_id.blank?
      return if current_notifications_root_recording&.id == target_id

      scope_key = current_root_scope_key if respond_to?(:current_root_scope_key, true)
      return if scope_key.blank?

      device_key = ::RecordingStudio::RootSwitchable.current_device_key
      return if device_key.blank?

      ::RecordingStudio::RootSwitchable.switch_root(
        controller: self,
        actor: ::RecordingStudio::RootSwitchable::Current.actor || current_notifications_actor,
        device_key: device_key,
        root_recording_id: target_id,
        scope_key: scope_key
      )
    rescue StandardError
      nil
    end

    # Override root-switch scope extraction so `scope=current_root` in the
    # notifications inbox filter cannot suppress the top-nav root dropdown.
    def recording_studio_root_switchable_scope_key
      params[:root_scope].presence || params[:scope_key].presence
    end
  end
end
