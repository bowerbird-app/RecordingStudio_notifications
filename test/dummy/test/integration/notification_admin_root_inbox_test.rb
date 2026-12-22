# frozen_string_literal: true

require "test_helper"
require "devise/test/integration_helpers"

class NotificationAdminRootInboxTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @owner = User.create!(
      email: "admin-inbox-owner-#{SecureRandom.uuid}@example.test",
      password: "Password123!",
      password_confirmation: "Password123!"
    )
    @staff = User.create!(
      email: "admin-inbox-staff-#{SecureRandom.uuid}@example.test",
      password: "Password123!",
      password_confirmation: "Password123!"
    )
    @member = User.create!(
      email: "admin-inbox-member-#{SecureRandom.uuid}@example.test",
      password: "Password123!",
      password_confirmation: "Password123!"
    )
    Current.actor = @owner
    @workspace = RecordingStudio.create_root_recording!(
      Workspace.create!(name: "Admin inbox #{SecureRandom.hex(4)}"),
      actor: @owner
    )
    bootstrap_owner!(@workspace, @owner)
    grant_view!(@workspace, @staff)
    grant_view!(@workspace, @member)
    @admin_root = grant_admin_root_view!(@owner, role: :admin)
    grant_admin_root_view!(@staff)
    RecordingStudioNotifications.notification_types.register(
      :admin_root_inbox_test,
      title_key: "dummy.notifications.literal.title",
      body_key: "dummy.notifications.literal.sentence",
      trigger_key: "recording_studio.notifications.types.generic.trigger",
      params: %i[text],
      sample_params: { text: "Sample" },
      label_key: "dummy.notifications.types.admin_root_inbox_test.label",
      default_channels: [:in_app],
      available_channels: [:in_app],
      audience: :admin,
      scope: :root
    )
    @staff_title = "Admin inbox staff #{SecureRandom.hex(4)}"
    @member_title = "Admin inbox member #{SecureRandom.hex(4)}"
    notify_admin_row(@staff, @staff_title)
    notify_admin_row(@member, @member_title)
    Current.actor = nil
  end

  teardown do
    Current.actor = nil
  end

  test "current_root inbox shows admin root notifications from another workspace" do
    sign_in @staff
    switch_to_root!(@staff, @workspace)

    get "/notifications"
    assert_response :success
    assert_includes response.body, @staff_title

    get "/notifications/notifications/menu.json"
    assert_response :success
    assert_includes JSON.parse(response.body).fetch("menu_html"), @staff_title
  end

  test "current_root inbox hides admin root notifications from members and after revocation" do
    sign_in @member
    switch_to_root!(@member, @workspace)

    get "/notifications"
    assert_response :success
    refute_includes response.body, @member_title

    sign_in @staff
    switch_to_root!(@staff, @workspace)
    get "/notifications"
    assert_response :success
    assert_includes response.body, @staff_title

    revoke_admin_root_access!(@staff)
    get "/notifications"
    assert_response :success
    refute_includes response.body, @staff_title
  end

  private

  def notify_admin_row(recipient, title)
    RecordingStudioNotifications.notify(
      params: { text: title },
      notification_type: :admin_root_inbox_test,
      recipient: recipient,
      actor: @owner,
      root_recording: @admin_root,
      idempotency_key: "admin-inbox-#{SecureRandom.uuid}"
    )
  end

  def bootstrap_owner!(recording, actor)
    result = RecordingStudioAccessible.bootstrap_owner_access!(recording: recording, actor: actor)
    raise result.error if result.failure?
  end

  def grant_view!(recording, actor)
    original = RecordingStudioAccessible.configuration.access_management_authorizer
    RecordingStudioAccessible.configuration.access_management_authorizer = ->(**) { true }
    result = RecordingStudioAccessible.grant_access(
      recording: recording,
      actor: actor,
      role: :view,
      manager_actor: @owner
    )
    raise result.error if result.failure?
  ensure
    RecordingStudioAccessible.configuration.access_management_authorizer = original
  end

  def switch_to_root!(actor, root)
    ensure_switch_page_view!(actor)
    patch "/recording_studio_root_switchable/v1/root_switch", params: {
      scope: "all_workspaces",
      root_switch: {
        root_recording_id: root.id,
        return_to: "/notifications"
      }
    }
  end
end
