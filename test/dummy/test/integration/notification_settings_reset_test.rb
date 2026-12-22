# frozen_string_literal: true

require "test_helper"
require "devise/test/integration_helpers"

class NotificationSettingsResetTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @user = User.create!(
      email: "settings-reset-#{SecureRandom.uuid}@example.test",
      password: "Password123!",
      password_confirmation: "Password123!"
    )
    RecordingStudioNotifications.notification_types.register(
      :settings_reset_visible,
      title_key: "dummy.notifications.literal.title",
      body_key: "dummy.notifications.literal.sentence",
      trigger_key: "recording_studio.notifications.types.generic.trigger",
      params: %i[text],
      sample_params: { text: "Sample" },

      label_key: "dummy.notifications.types.settings_reset_visible.label",
      default_channels: [:in_app],
      available_channels: %i[in_app email],
      allowed_cadences: %i[individual daily weekly],
      default_cadence: :weekly
    )
    RecordingStudioNotifications.notification_types.register(
      :settings_reset_hidden,
      title_key: "dummy.notifications.literal.title",
      body_key: "dummy.notifications.literal.sentence",
      trigger_key: "recording_studio.notifications.types.generic.trigger",
      params: %i[text],
      sample_params: { text: "Sample" },

      label_key: "dummy.notifications.types.settings_reset_hidden.label",
      default_channels: [:in_app],
      available_channels: [:in_app],
      allowed_cadences: %i[individual daily weekly],
      default_cadence: :weekly,
      visible_to: ->(_recipient) { false }
    )
  end

  test "reset requires a signed-in recipient" do
    RecordingStudioNotifications::Preference.set!(
      recipient: @user,
      notification_type: :settings_reset_visible,
      channel: :in_app,
      enabled: false
    )

    post "/notifications/settings/reset"

    assert_redirected_to "/users/sign_in"
    refute RecordingStudioNotifications::Preference.enabled_for?(
      recipient: @user,
      notification_type: :settings_reset_visible,
      channel: :in_app,
      default: true
    )
  end

  test "settings put reset to defaults in the default layout page nav" do
    sign_in @user

    get "/notifications/settings"

    assert_response :success
    assert_select "body[data-recording-studio-default-layout=true]", count: 1
    assert_select "header .fp-top-nav__right a[data-turbo-method='post'][data-turbo-confirm=?]",
                  "Reset these notification settings to the defaults?",
                  text: "Reset to defaults"
    assert_select "main form[action='/notifications/settings']", count: 0
    assert_select "main form[action='/notifications/settings/reset']", count: 0

    get "/notifications/settings/settings_reset_visible/edit"

    assert_response :success
    assert_select "form[action='/notifications/settings/settings_reset_visible'] button", text: "Save settings"
  end

  test "reset restores visible channel and cadence defaults and leaves hidden types alone" do
    sign_in @user
    RecordingStudioNotifications::Preference.set!(
      recipient: @user,
      notification_type: :settings_reset_visible,
      channel: :in_app,
      enabled: false
    )
    RecordingStudioNotifications::Preference.set!(
      recipient: @user,
      notification_type: :settings_reset_visible,
      channel: :email,
      enabled: true
    )
    RecordingStudioNotifications::Preference.set_cadence!(
      recipient: @user,
      notification_type: :settings_reset_visible,
      cadence: :daily
    )
    RecordingStudioNotifications::Preference.set!(
      recipient: @user,
      notification_type: :settings_reset_hidden,
      channel: :in_app,
      enabled: false
    )
    RecordingStudioNotifications::Preference.set_cadence!(
      recipient: @user,
      notification_type: :settings_reset_hidden,
      cadence: :daily
    )

    post "/notifications/settings/reset"

    assert_redirected_to "/notifications/settings"
    follow_redirect!
    assert_includes response.body, "Notification settings reset."
    assert RecordingStudioNotifications::Preference.enabled_for?(
      recipient: @user,
      notification_type: :settings_reset_visible,
      channel: :in_app,
      default: true
    )
    refute RecordingStudioNotifications::Preference.enabled_for?(
      recipient: @user,
      notification_type: :settings_reset_visible,
      channel: :email,
      default: false
    )
    assert_equal :weekly, RecordingStudioNotifications::Preference.cadence_for(
      recipient: @user,
      notification_type: :settings_reset_visible,
      default: :weekly
    )
    assert_equal 0, RecordingStudioNotifications::Preference.where(
      recipient: @user,
      notification_type: "settings_reset_visible"
    ).count
    refute RecordingStudioNotifications::Preference.enabled_for?(
      recipient: @user,
      notification_type: :settings_reset_hidden,
      channel: :in_app,
      default: true
    )
    assert_equal :daily, RecordingStudioNotifications::Preference.cadence_for(
      recipient: @user,
      notification_type: :settings_reset_hidden,
      default: :weekly
    )
  end
end
