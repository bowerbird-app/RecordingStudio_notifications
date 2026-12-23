# frozen_string_literal: true

require "test_helper"
require "devise/test/integration_helpers"

class NotificationBellShellTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @owner = User.create!(
      email: "bell-shell-owner-#{SecureRandom.uuid}@example.test",
      password: "Password123!",
      password_confirmation: "Password123!"
    )
    @viewer = User.create!(
      email: "bell-shell-viewer-#{SecureRandom.uuid}@example.test",
      password: "Password123!",
      password_confirmation: "Password123!"
    )
    Current.actor = @owner
    @root = root_for("0 bell shell #{SecureRandom.hex(4)}")
    @other_root = root_for("1 bell shell other #{SecureRandom.hex(4)}")
    @denied_root = root_for("9 bell shell denied #{SecureRandom.hex(4)}")
    bootstrap_owner!(@root, @owner)
    bootstrap_owner!(@other_root, @owner)
    bootstrap_owner!(@denied_root, @owner)
    grant!(@root, @viewer, :view)
    grant!(@other_root, @viewer, :view)

    @read_title = "Read mention #{SecureRandom.hex(4)}"
    notify(@root, "Unread one #{SecureRandom.hex(4)}")
    notify(@root, "Unread two #{SecureRandom.hex(4)}")
    notify(@root, @read_title, read: true)
    notify(@other_root, "Other root #{SecureRandom.hex(4)}")
    notify(@denied_root, "Denied root #{SecureRandom.hex(4)}")
    notify_rootless("Rootless #{SecureRandom.hex(4)}")

    @original_scope = RecordingStudioNotifications.configuration.default_inbox_scope
    Current.actor = nil
    sign_in @viewer
    switch_to_root!(@root)
  end

  teardown do
    Current.actor = nil
    RecordingStudioNotifications.configuration.default_inbox_scope = @original_scope if @original_scope
  end

  test "the bell shell shows the current root unread count in the page html" do
    get "/"

    assert_response :success
    assert_bell_count(3)
    assert_select "[data-controller=?]", "recording-studio-notifications--notification-polling"
    assert_select "[data-recording-studio-notifications--notification-polling-count-known-value=?]", "true"
    assert_select "[data-recording-studio-notifications--notification-polling-count-value=?]", "3"
    assert_includes response.body, "Loading notifications"
    assert_menu_loading_skeleton(response.body)
    refute_includes response.body, "fp-spinner"

    get "/notifications/notifications/menu.json", params: { limit: 5 }

    assert_response :success
    payload = JSON.parse(response.body)
    assert_equal 3, payload.fetch("unread_count")
    refute_includes payload.fetch("menu_html"), "No recent notifications"
  end

  test "a notification on a root the viewer cannot access is left out of the shell count" do
    RecordingStudioNotifications.configuration.default_inbox_scope = "all"

    get "/"

    assert_response :success
    assert_bell_count(4)

    get "/notifications/notifications/menu.json", params: { limit: 25 }

    assert_equal 4, JSON.parse(response.body).fetch("unread_count")
  end

  test "the bell panel is a skeleton until a fetched menu is empty" do
    quiet = User.create!(
      email: "bell-shell-empty-#{SecureRandom.uuid}@example.test",
      password: "Password123!",
      password_confirmation: "Password123!"
    )
    sign_in quiet

    get "/"

    assert_response :success
    assert_select "[data-recording-studio-notifications--notification-polling-target=?]", "content" do
      assert_select "[data-controller=?] > div [role=status][aria-busy=true]", "flat-pack--popover", minimum: 1
      assert_select "[data-controller=?] > div ul.flat-pack-list-divided li", "flat-pack--popover", count: 5
    end
    assert_select "template[data-recording-studio-notifications--notification-polling-target=?]", "loading" do
      assert_select "[role=status][aria-busy=true]", minimum: 1
      assert_select "ul.flat-pack-list-divided li", count: 5
    end
    refute_includes response.body, "No recent notifications"
    refute_includes response.body, "fp-spinner"

    get "/notifications/notifications/menu.json", params: { limit: 5 }

    assert_response :success
    menu_html = JSON.parse(response.body).fetch("menu_html")
    assert_includes menu_html, "No recent notifications"
    refute_includes menu_html, "fp-spinner"
    refute_includes menu_html, "--skeleton-background-color"
  end

  test "the loading skeleton caps rows to the menu limit" do
    html = ApplicationController.render(
      inline: "<%= recording_studio_notifications_async_menu(recipient: recipient, limit: 2) %>",
      locals: { recipient: @viewer }
    )

    document = Nokogiri::HTML(html)
    loading = document.at_css("template[data-recording-studio-notifications--notification-polling-target=loading]")
    panel = document.at_css("[data-controller~='flat-pack--popover'] > div")

    assert_equal 2, loading.css("ul.flat-pack-list-divided li").size
    assert_equal 2, panel.css("ul.flat-pack-list-divided li").size
    assert_includes html, "Loading notifications"
  end

  test "the loading state falls back to a spinner when the skeleton component is missing" do
    original = FlatPack::Skeleton::Component
    FlatPack::Skeleton.send(:remove_const, :Component)

    get "/"

    assert_response :success
    assert_includes response.body, "Loading notifications"
    assert_includes response.body, "fp-spinner"
    refute_includes response.body, "--skeleton-background-color"
  ensure
    FlatPack::Skeleton.const_set(:Component, original) unless defined?(FlatPack::Skeleton::Component)
  end

  test "zero unread renders the bell without a count badge" do
    quiet = User.create!(
      email: "bell-shell-quiet-#{SecureRandom.uuid}@example.test",
      password: "Password123!",
      password_confirmation: "Password123!"
    )
    sign_in quiet

    get "/"

    assert_response :success
    assert_select "button[aria-label='Notifications']", count: 1
    assert_select "button[aria-label='Notifications'] span[aria-hidden='true']", count: 0
  end

  test "the count leaves out a root the viewer cannot access" do
    scope = RecordingStudioNotifications::Services::InboxScope
    RecordingStudioNotifications.configuration.default_inbox_scope = "all"

    get "/notifications/notifications/menu.json", params: { count_only: 1 }

    assert_response :success
    assert_count_only(4)

    without_sql_root_ids do
      plain = scope.unread_count(
        scope.relation(recipient: @viewer, actor: @viewer, root_recording: @root, inbox_scope: "all")
      )
      assert_equal 5, plain

      queries = []
      callback = lambda { |*, payload| queries << payload[:sql].to_s }
      ActiveSupport::Notifications.subscribed(callback, "sql.active_record") do
        get "/notifications/notifications/menu.json", params: { count_only: 1, inbox_scope: "all" }
      end

      assert_response :success
      assert_count_only(4)
      assert queries.none? { |sql|
        sql.match?(/COUNT/i) && sql.include?("recording_studio_notifications_notifications")
      }
    end
  end

  test "the poll is unchanged until a notification arrives and the menu renders on open" do
    notice = session.dig("flash", "flashes", "notice").to_s
    assert_includes notice, "now active"

    partials = []
    ActiveSupport::Notifications.subscribed(lambda { |*, payload|
      partials << payload[:identifier].to_s
    }, "render_partial.action_view") do
      get "/notifications/notifications/menu.json", params: { count_only: 1 }
    end

    assert_response :success
    etag = response.headers["ETag"]
    assert etag.present?
    assert_count_only(3)
    assert partials.none? { |identifier| identifier.include?("menu") }
    assert_nil page_work_header

    get "/notifications/notifications/menu.json",
        params: { count_only: 1 },
        headers: { "If-None-Match" => etag }

    assert_response :not_modified
    assert_predicate response.body, :blank?
    assert_includes session.dig("flash", "flashes", "notice").to_s, "now active"

    title = "Fresh arrival #{SecureRandom.hex(4)}"
    notify(@root, title)

    opened = []
    ActiveSupport::Notifications.subscribed(lambda { |*, payload|
      opened << payload[:identifier].to_s
    }, "render_partial.action_view") do
      get "/notifications/notifications/menu.json", params: { limit: 5 }
    end

    assert_response :success
    assert_equal "1", page_work_header
    menu_html = JSON.parse(response.body).fetch("menu_html")
    assert_includes menu_html, title
    assert opened.any? { |identifier| identifier.include?("menu") }

    get "/notifications/notifications/menu.json",
        params: { count_only: 1 },
        headers: { "If-None-Match" => etag }

    assert_response :success
    assert_count_only(4)
    assert_nil page_work_header
  end

  test "an unauthenticated poll is rejected" do
    sign_out @viewer

    get "/notifications/notifications/menu.json", params: { count_only: 1 }

    assert_response :unauthorized
    refute_includes response.body, "menu_html"
    refute_includes response.body, "unread_count"
  end

  test "the poll uses the page root and skips root-switch listing" do
    get "/"

    assert_response :success
    root_id = css_select("[data-recording-studio-notifications--notification-polling-root-id-value]").first["data-recording-studio-notifications--notification-polling-root-id-value"]
    assert_equal @root.id, root_id

    listing = []
    ActiveSupport::Notifications.subscribed(lambda { |*, payload|
      listing << payload[:sql].to_s
    }, "sql.active_record") do
      get "/notifications/notifications/menu.json", params: { count_only: 1, root_recording_id: root_id }
    end

    assert_response :success
    assert_count_only(3)
    assert listing.none? { |sql| sql.include?("recording_studio_root_switchable_selections") }
    assert listing.none? { |sql| sql.match?(/ORDER BY "workspaces"\."name"/) }

    get "/notifications/notifications/menu.json", params: { count_only: 1 }

    assert_response :success
    assert_count_only(3)
  end

  test "the poll refuses to skip authentication" do
    RecordingStudioNotifications::MenuPollsController.apply_skipped_before_actions!

    original = RecordingStudioNotifications.configuration.menu_poll_skipped_before_actions
    RecordingStudioNotifications.configuration.menu_poll_skipped_before_actions = [:authenticate_user!]

    error = assert_raises(ArgumentError) do
      RecordingStudioNotifications::MenuPollsController.apply_skipped_before_actions!
    end
    assert_includes error.message, "authenticate_user!"

    RecordingStudioNotifications.configuration.menu_poll_skipped_before_actions = [:missing_page_work]
    assert_raises(ArgumentError) do
      RecordingStudioNotifications::MenuPollsController.apply_skipped_before_actions!
    end
  ensure
    RecordingStudioNotifications.configuration.menu_poll_skipped_before_actions = original
  end

  test "the poll counts visible rows when sql root ids are unavailable" do
    RecordingStudioNotifications.configuration.default_inbox_scope = "all"

    without_sql_root_ids do
      get "/notifications/notifications/menu.json", params: { count_only: 1, inbox_scope: "all" }

      assert_response :success
      assert_count_only(4)
      refute_includes response.body, "menu_html"
    end
  end

  test "a root the actor cannot view does not replace the resolved root" do
    get "/notifications/notifications/menu.json", params: { count_only: 1, root_recording_id: @denied_root.id }

    assert_response :success
    assert_count_only(3)

    get "/notifications/notifications/menu.json", params: { count_only: 1, root_recording_id: "not-a-root" }

    assert_response :success
    assert_count_only(3)

    get "/notifications/notifications/menu.json", params: { count_only: 1, root_recording_id: SecureRandom.uuid }

    assert_response :success
    assert_count_only(3)
  end

  test "the fallback shell does not use a plain unread count" do
    scope = RecordingStudioNotifications::Services::InboxScope
    RecordingStudioNotifications.configuration.default_inbox_scope = "all"

    without_sql_root_ids do
      plain = scope.unread_count(
        scope.relation(recipient: @viewer, actor: @viewer, root_recording: @root, inbox_scope: "all")
      )
      assert_equal 5, plain

      queries = []
      callback = lambda { |*, payload| queries << payload[:sql].to_s }
      ActiveSupport::Notifications.subscribed(callback, "sql.active_record") { get "/" }

      assert_response :success
      assert_select "button[aria-label='Notifications']", count: 1
      assert_select "button[aria-label='Notifications'] span[aria-hidden='true']", count: 0
      assert_select "[data-recording-studio-notifications--notification-polling-count-known-value=?]", "false"
      assert_select "[data-recording-studio-notifications--notification-polling-count-value]", count: 0
      refute_includes response.body, "Notifications, #{plain} unread"
      assert queries.none? { |sql|
        sql.match?(/COUNT/i) && sql.include?("recording_studio_notifications_notifications")
      }
    end
  end

  private

  def page_work_header
    response.headers["X-Recording-Studio-Page-Work"]
  end

  def assert_count_only(count)
    payload = JSON.parse(response.body)
    assert_equal ["unread_count"], payload.keys
    assert_equal count, payload.fetch("unread_count")
    refute_includes response.body, "menu_html"
  end

  def without_sql_root_ids
    RecordingStudioAccessible.define_singleton_method(:authorized_root_recording_ids_supported?) { false }
    yield
  ensure
    RecordingStudioAccessible.singleton_class.remove_method(:authorized_root_recording_ids_supported?)
  end

  def assert_menu_loading_skeleton(html)
    document = Nokogiri::HTML(html)
    loading = document.at_css("template[data-recording-studio-notifications--notification-polling-target=loading]")
    panel = document.at_css("[data-controller~='flat-pack--popover'] > div")

    [ loading, panel ].each do |node|
      status = node.at_css("[role=status][aria-busy=true]")
      assert status, "expected a busy loading status"
      assert_equal "Loading notifications", status.at_css(".sr-only")&.text
      assert_equal 5, node.css("ul.flat-pack-list-divided li").size
      assert node.at_css("[style*='--skeleton-background-color'], [class*='--skeleton-background-color']")
      node.css("ul.flat-pack-list-divided li").each do |row|
        assert row.at_css(".mr-2.shrink-0")
        assert row.at_css(".min-w-0.flex-1")
        assert row.at_css(".ml-2.shrink-0")
      end
    end
  end

  def assert_bell_count(count)
    assert_select "button[aria-label=?]", "Notifications, #{count} unread", count: 1 do
      assert_select "span[aria-hidden='true']", text: count.to_s, count: 1
    end
  end

  def notify(root, title, read: false)
    notification = RecordingStudioNotifications::Notification.create!(
      title_key: "dummy.notifications.literal.title",
      params: { text: title },
      recipient: @viewer,
      actor: @owner,
      notification_type: :mention,
      root_recording: root
    )
    notification.mark_read! if read
    notification
  end

  def notify_rootless(title)
    RecordingStudioNotifications::Notification.create!(
      title_key: "dummy.notifications.literal.title",
      params: { text: title },
      recipient: @viewer,
      actor: @owner,
      notification_type: :system_announcement,
    )
  end

  def root_for(name)
    RecordingStudio.create_root_recording!(Workspace.create!(name: name), actor: @owner)
  end

  def bootstrap_owner!(recording, actor)
    result = RecordingStudioAccessible.bootstrap_owner_access!(recording: recording, actor: actor)
    raise result.error if result.failure?
  end

  def grant!(recording, actor, role)
    return if RecordingStudioAccessible.authorized?(actor: actor, recording: recording, role: role)

    original = RecordingStudioAccessible.configuration.access_management_authorizer
    RecordingStudioAccessible.configuration.access_management_authorizer = ->(**) { true }
    result = RecordingStudioAccessible.grant_access(
      recording: recording,
      actor: actor,
      role: role,
      manager_actor: @owner
    )
    raise result.error if result.failure?
  ensure
    RecordingStudioAccessible.configuration.access_management_authorizer = original
  end

  def switch_to_root!(root)
    ensure_switch_page_view!(@viewer)
    patch "/recording_studio_root_switchable/v1/root_switch", params: {
      scope: "all_workspaces",
      root_switch: {
        root_recording_id: root.id,
        return_to: "/"
      }
    }
  end
end
