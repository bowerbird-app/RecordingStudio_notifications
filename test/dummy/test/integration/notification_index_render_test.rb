# frozen_string_literal: true

require "test_helper"
require "devise/test/integration_helpers"

class NotificationIndexRenderTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @user = User.create!(
      email: "inbox-render-#{SecureRandom.uuid}@example.test",
      password: "Password123!",
      password_confirmation: "Password123!"
    )
    sign_in @user
  end

  test "notifications index and inbox root render" do
    get "/notifications/notifications"

    assert_response :success
    assert_includes response.body, "border-2 border-[var(--card-border-color)]"

    get "/notifications"

    assert_response :success
    assert_includes response.body, "border-2 border-[var(--card-border-color)]"
    assert_includes response.body, ">Notifications</h1>"

    get "/"

    assert_response :success
    ["Try it", "FlatPack usage"].each do |title|
      assert_select ".fp-card", text: /#{Regexp.escape(title)}/ do |cards|
        assert_equal 1, cards.size
        assert_includes cards.first["class"], "border-2 border-[var(--card-border-color)]"
      end
    end
  end

  test "inbox back follows history and has no close control" do
    home = main_app.root_path

    get "/notifications"

    assert_response :success
    assert_select "h1", text: "Notifications", count: 1
    assert_select "nav[aria-label='Page navigation']", count: 1 do
      assert_select "button[aria-label='Go back'][data-action='click->flat-pack--page-nav#back']", count: 1
      assert_select "a[aria-label='Go back']", count: 0
      assert_select "a[href='#{home}']", count: 0
      assert_select "a[aria-label='Home']", count: 0
      assert_select "a[aria-label='Close']", count: 0
    end
    assert_select "nav[aria-label='Page navigation'][data-flat-pack--page-nav-fallback-url-value]", count: 0
  end

  test "settings back points to the inbox and has no close control" do
    inbox = "/notifications/notifications"
    home = main_app.root_path

    ["/notifications/settings", "/notifications/settings?return_to=%2F"].each do |path|
      get path

      assert_response :success
      assert_select "h1", text: "Notification settings", count: 1
      assert_select "nav[aria-label='Page navigation']", count: 1 do
        assert_select "a[aria-label='Notifications'][href='#{inbox}']", count: 1
        assert_select "a[href='#{home}']", count: 0
        assert_select "a[aria-label='Home']", count: 0
        assert_select "a[aria-label='Close']", count: 0
        assert_select "button[aria-label='Go back']", count: 0
      end
    end
  end

  test "inbox clear all and settings render in the page nav and clear all still clears" do
    clear_all = "/notifications/notifications/clear_all"
    settings = "/notifications/settings"

    get "/notifications"

    assert_response :success
    assert_select "h1", text: "Notifications", count: 1
    assert_select "#notifications-title", count: 0
    assert_select "nav[aria-label='Page navigation'] a[aria-label='Home']", count: 0
    assert_select "nav[aria-label='Page navigation'] a[aria-label='Close']", count: 0
    assert_select ".fp-button-group-menu", count: 1 do
      assert_select "a[href='#{clear_all}']", count: 0
      assert_select ".fp-button-group-menu__row a[href='#{settings}']", text: "Settings", count: 1
      assert_select ".fp-button-group-menu__panel a.fp-menu-row[href='#{settings}']", count: 1
      assert_select "button.fp-button-group-menu__trigger[aria-label='Menu']", count: 1
    end

    RecordingStudioNotifications::Notification.create!(
      title_key: "dummy.notifications.types.system_announcement.title",
      body_key: "dummy.notifications.types.system_announcement.body",
      params: { name: "Sam", time: "22:00" },
      recipient: @user,
      notification_type: :system_announcement,
      created_at: Time.current,
      updated_at: Time.current
    )

    get "/notifications"

    assert_response :success
    assert_select ".fp-button-group-menu", count: 1 do
      assert_select ".fp-button-group-menu__row a[href='#{clear_all}'][data-turbo-method='patch'][data-turbo-stream='true']", text: "Clear all", count: 1
      assert_select ".fp-button-group-menu__row a[href='#{settings}']", text: "Settings", count: 1
      assert_select ".fp-button-group-menu__panel a.fp-menu-row[href='#{clear_all}'][data-turbo-method='patch'][data-turbo-stream='true']", text: "Clear all", count: 1
      assert_select ".fp-button-group-menu__panel a.fp-menu-row[href='#{settings}']", text: "Settings", count: 1
    end
    row = css_select(".fp-button-group-menu__row").first.to_s
    assert_operator row.index("Clear all"), :<, row.index("Settings")

    patch clear_all, as: :turbo_stream

    assert_response :success
    assert_equal "text/vnd.turbo-stream.html; charset=utf-8", response.content_type
    assert_includes response.body, "action=\"remove\" targets=\"a[href=&quot;#{clear_all}&quot;]\""
    assert_includes response.body, "action=\"update\" target=\"notifications-list\""
    refute_includes response.body, "Clear all"

    get "/notifications"

    assert_response :success
    assert_select ".fp-button-group-menu a[href='#{clear_all}']", count: 0
    assert_select ".fp-button-group-menu__row a[href='#{settings}']", text: "Settings", count: 1
    assert_select ".fp-button-group-menu__panel a.fp-menu-row[href='#{settings}']", text: "Settings", count: 1
    refute RecordingStudioNotifications::Notification.where(recipient: @user, notification_type: "system_announcement").first.unread?
  end
end
