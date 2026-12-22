# frozen_string_literal: true

require "test_helper"
require "devise/test/integration_helpers"

class NotificationAdminRootSettingsTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @member = User.create!(
      email: "admin-settings-member-#{SecureRandom.uuid}@example.test",
      password: "Password123!",
      password_confirmation: "Password123!"
    )
    @staff = User.create!(
      email: "admin-settings-staff-#{SecureRandom.uuid}@example.test",
      password: "Password123!",
      password_confirmation: "Password123!"
    )
    @owner = User.create!(
      email: "admin-settings-owner-#{SecureRandom.uuid}@example.test",
      password: "Password123!",
      password_confirmation: "Password123!"
    )
    grant_admin_root_view!(@owner, role: :admin)
    grant_admin_root_view!(@staff)
    register_admin_type(:admin_root_settings_test)
    register_admin_type(
      :admin_root_settings_proc_test,
      visible_to: ->(recipient) { recipient.email.end_with?("@staff.example.test") }
    )
    @staff.update!(email: "admin-settings-staff-#{SecureRandom.uuid}@staff.example.test")
  end

  test "settings use Accessible admin_root by default" do
    assert_equal RecordingStudioAccessible.admin_root, RecordingStudioNotifications.configuration.resolve_admin_root
  end

  test "settings hide admin types when admin_root_resolver is nil" do
    original = RecordingStudioNotifications.configuration.admin_root_resolver
    RecordingStudioNotifications.configuration.admin_root_resolver = nil
    sign_in @staff

    get "/notifications/settings"

    assert_response :success
    refute_includes response.body, "Admin root settings test"
    get "/notifications/settings/admin_root_settings_test/edit"
    assert_response :not_found
  ensure
    RecordingStudioNotifications.configuration.admin_root_resolver = original
  end

  test "settings hide admin types from members and show them to admin root actors" do
    sign_in @member

    get "/notifications/settings"
    assert_response :success
    refute_includes response.body, "Admin root settings test"
    get "/notifications/settings/admin_root_settings_test/edit"
    assert_response :not_found
    patch "/notifications/settings/admin_root_settings_test", params: { channels: ["in_app"] }
    assert_response :not_found

    sign_in @staff
    get "/notifications/settings"
    assert_response :success
    assert_includes response.body, "Admin root settings test"
    get "/notifications/settings/admin_root_settings_test/edit"
    assert_response :success
    patch "/notifications/settings/admin_root_settings_test", params: { channels: ["in_app"] }
    assert_response :redirect
  end

  test "admin types with visible_to require both admin root access and the proc" do
    other_staff = User.create!(
      email: "admin-settings-other-#{SecureRandom.uuid}@example.test",
      password: "Password123!",
      password_confirmation: "Password123!"
    )
    grant_admin_root_view!(other_staff)

    sign_in other_staff
    get "/notifications/settings"
    assert_response :success
    refute_includes response.body, "Admin root settings proc test"
    get "/notifications/settings/admin_root_settings_proc_test/edit"
    assert_response :not_found

    sign_in @staff
    get "/notifications/settings"
    assert_response :success
    assert_includes response.body, "Admin root settings proc test"
    get "/notifications/settings/admin_root_settings_proc_test/edit"
    assert_response :success
  end

  test "reset skips admin types the recipient cannot manage" do
    sign_in @member
    RecordingStudioNotifications::Preference.set!(
      recipient: @member,
      notification_type: :admin_root_settings_test,
      channel: :in_app,
      enabled: false
    )

    post "/notifications/settings/reset"

    assert_redirected_to "/notifications/settings"
    refute RecordingStudioNotifications::Preference.enabled_for?(
      recipient: @member,
      notification_type: :admin_root_settings_test,
      channel: :in_app,
      default: true
    )
  end

  private

  def register_admin_type(key, visible_to: nil)
    RecordingStudioNotifications.notification_types.register(
      key,
      title_key: "dummy.notifications.literal.title",
      body_key: "dummy.notifications.literal.sentence",
      trigger_key: "recording_studio.notifications.types.generic.trigger",
      params: %i[text],
      sample_params: { text: "Sample" },
      label_key: "dummy.notifications.types.#{key}.label",
      default_channels: [:in_app],
      available_channels: [:in_app],
      audience: :admin,
      visible_to: visible_to,
      scope: :optional_root
    )
  end
end
