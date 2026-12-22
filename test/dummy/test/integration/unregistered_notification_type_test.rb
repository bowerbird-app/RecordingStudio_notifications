# frozen_string_literal: true

require "test_helper"
require "devise/test/integration_helpers"

class UnregisteredNotificationTypeTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @user = User.create!(
      email: "unregistered-type-#{SecureRandom.uuid}@example.test",
      password: "Password123!",
      password_confirmation: "Password123!"
    )
    sign_in @user
  end

  test "inbox menu and unread count skip a stored notification whose type is gone" do
    kept = create_notice("Kept mention", type: :mention)
    retired = create_notice("Retired digest", type: :mention)
    retired.update_column(:notification_type, "admin_signup_digest")

    get "/"
    assert_response :success
    assert_select "button[aria-label=?]", "Notifications, 1 unread"
    assert_select "[data-recording-studio-notifications--notification-polling-target=?]", "error" do
      assert_select "p", text: "Couldn't load notifications"
    end

    get "/notifications"
    assert_response :success
    assert_includes response.body, "Kept mention"
    refute_includes response.body, "Retired digest"

    get "/notifications/notifications/menu.json", params: { limit: 5 }
    assert_response :success
    payload = JSON.parse(response.body)
    titles = payload.fetch("notifications").map { |item| item.fetch("title") }
    assert_equal 1, payload.fetch("unread_count")
    assert_includes titles, "Kept mention"
    refute_includes titles, "Retired digest"

    get "/notifications/notifications/menu.json", params: { count_only: 1 }
    assert_response :success
    assert_equal 1, JSON.parse(response.body).fetch("unread_count")

    assert RecordingStudioNotifications::Notification.exists?(retired.id)
    assert kept.reload.unread?
    assert retired.reload.unread?
  end

  test "rollup grouping skips a stored notification whose type is gone" do
    original = RecordingStudioNotifications.configuration.rollup_delivery_enabled
    RecordingStudioNotifications.configuration.rollup_delivery_enabled = true
    kept = create_notice("Kept daily", type: :mention)
    retired = create_notice("Retired staff message", type: :mention)
    retired.update_column(:notification_type, "message_received_staff")

    get "/notifications"
    assert_response :success
    assert_includes response.body, "Kept daily"
    refute_includes response.body, "Retired staff message"

    get "/notifications/notifications/menu.json", params: { limit: 5 }
    assert_response :success
    payload = JSON.parse(response.body)
    assert_equal 1, payload.fetch("unread_count")
    refute_includes payload.fetch("menu_html"), "Retired staff message"
    assert kept.reload.unread?
  ensure
    RecordingStudioNotifications.configuration.rollup_delivery_enabled = original
  end

  test "creating a notification with an unregistered type is still rejected" do
    error = assert_raises(ArgumentError) do
      RecordingStudioNotifications.notify(
        notification_type: :admin_signup_digest,
        recipient: @user,
        params: { name: "Riley", page: "Roadmap" }
      )
    end
    assert_equal "notification_type is not registered", error.message

    notification = RecordingStudioNotifications::Notification.new(
      title_key: "dummy.notifications.literal.title",
      params: { text: "Nope" },
      recipient: @user,
      notification_type: "admin_signup_digest"
    )
    refute notification.valid?
    assert_includes notification.errors[:notification_type], "is not registered"
  end

  test "mark read still works after the stored type is removed" do
    notification = create_notice("Still markable", type: :mention)
    notification.update_column(:notification_type, "admin_signup_digest")

    patch "/notifications/notifications/#{notification.id}/mark_read"
    assert_response :redirect
    assert notification.reload.read?
  end

  private

  def create_notice(title, type:)
    RecordingStudioNotifications::Notification.create!(
      title_key: "dummy.notifications.literal.title",
      params: { text: title },
      recipient: @user,
      notification_type: type
    )
  end
end
