# frozen_string_literal: true

require "test_helper"
require "devise/test/integration_helpers"

class NotificationCadenceSettingsTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @user = User.find_or_create_by!(email: "cadence-settings-#{SecureRandom.uuid}@example.test") do |record|
      record.password = "Password123!"
      record.password_confirmation = "Password123!"
    end
    RecordingStudioNotifications.notification_types.register(
      :settings_cadence_test,
      title_key: "dummy.notifications.literal.title",
      body_key: "dummy.notifications.literal.sentence",
      trigger_key: "recording_studio.notifications.types.generic.trigger",
      params: %i[text],
      sample_params: { text: "Sample" },

      label_key: "dummy.notifications.types.settings_cadence_test.label",
      scope: :global,
      default_channels: [:in_app],
      available_channels: [:in_app],
      allowed_cadences: %i[individual daily weekly],
      default_cadence: :weekly
    )
    RecordingStudioNotifications.notification_types.register(
      :required_settings_cadence_test,
      title_key: "dummy.notifications.literal.title",
      body_key: "dummy.notifications.literal.sentence",
      trigger_key: "recording_studio.notifications.types.generic.trigger",
      params: %i[text],
      sample_params: { text: "Sample" },

      label_key: "dummy.notifications.types.required_settings_cadence_test.label",
      scope: :global,
      default_channels: [:in_app],
      required_channels: [:in_app],
      available_channels: [:in_app],
      allowed_cadences: %i[daily weekly],
      default_cadence: :weekly,
      required_cadence: :daily
    )
    grant_admin_root_view!(@user)
    sign_in @user
  end

  test "settings list each type and the edit page shows channels and frequency" do
    assert RecordingStudioNotifications.channels.registered?(:email)
    assert_equal "notifications@example.test", RecordingStudioNotificationsEmail.configuration.from

    get "/notifications/settings"

    assert_response :success
    assert_includes response.body, "Settings cadence test"
    assert_includes response.body, "In app · Weekly"
    assert_includes response.body, "In app · Daily"
    assert_includes response.body, 'href="/notifications/settings/settings_cadence_test/edit"'
    assert_select "a[data-modal-id='notification-setting-settings_cadence_test'][data-turbo-frame='notification-setting-settings_cadence_test-screen']"
    assert_select "#notification-setting-settings_cadence_test[data-controller*='flat-pack--modal']"
    assert_select "#notification-settings-groups .fp-card__title, #notification-settings-groups h2"
    assert_select "#notification-settings-groups .flat-pack-list-item-trailing svg[aria-hidden='true']"
    assert_select "#notification-settings-groups .grid.lg\\:grid-cols-3.items-start"
    assert_select "#notification-settings-groups .md\\:col-span-2 .fp-card"
    refute_includes response.body, ">Channel</label>"
    refute_includes response.body, "rsn-settings-type-list"
    refute_includes response.body, "rsn-required-channel-chip"
    refute_includes response.body, "Change notification cadence."
    refute_includes response.body, "This cadence is required for required settings cadence test."

    get "/notifications/settings/settings_cadence_test/edit",
        headers: { "Turbo-Frame" => "notification-setting-settings_cadence_test-screen" }

    assert_response :success
    assert_select "turbo-frame#notification-setting-settings_cadence_test-screen"
    assert_select "[data-fp-screen][data-title='Settings cadence test']"
    assert_select "h1", count: 0
    assert_select "button", text: "Save settings"
    refute_includes response.body, "Reset to defaults"
    refute_includes response.body, "Notification settings"

    get "/notifications/settings/settings_cadence_test/edit"

    assert_response :success
    assert_select "h1", text: "Settings cadence test"
    assert_select "legend", text: "Channels"
    assert_select "input[type=checkbox][name='channels[]'][value=in_app][checked]"
    assert_select "input[type=checkbox][name='channels[]'][value=in_app][disabled]", count: 0
    assert_select "label", text: "Frequency"
    assert_select "option[value=weekly][selected]", text: "Weekly"
    assert_select "option[value=individual]", text: "Instant"
    assert_select "option", text: "Individual", count: 0
    assert_select "button", text: "Save settings"

    get "/notifications/settings/required_settings_cadence_test/edit"

    assert_response :success
    assert_select "input[type=checkbox][value=in_app][checked][disabled]"
    assert_select "p", text: "HOST This channel can't be removed"
    refute_includes response.body, "data-tooltip="
    assert_select "select[name=cadence][disabled]"
    assert_select "option[value=daily][selected]", text: "Daily"

    get "/notifications/settings/system_announcement/edit"

    assert_response :success
    assert_select "input[type=checkbox][value=in_app][checked][disabled]"
    assert_select "input[type=checkbox][name='channels[]'][value=email]"
    assert_select "input[type=checkbox][name='channels[]'][value=email][checked]", count: 0
    assert_select "select[name=cadence][disabled] option[value=individual][selected]", text: "Instant"
  end

  test "saving from the settings dialog closes it and updates the list" do
    patch "/notifications/settings/settings_cadence_test",
          params: { channels: [""], cadence: "daily" },
          headers: {
            "Turbo-Frame" => "notification-setting-settings_cadence_test-screen",
            "Accept" => "text/vnd.turbo-stream.html"
          }

    assert_response :success
    assert_equal "text/vnd.turbo-stream.html", response.media_type
    assert_includes response.body, 'action="flat_pack_modal_close"'
    assert_includes response.body, 'target="notification-setting-settings_cadence_test"'
    assert_includes response.body, "Notification preferences updated."
    assert_includes response.body, "None · Daily"
    assert_equal :daily, RecordingStudioNotifications::Preference.cadence_for(
      recipient: @user,
      notification_type: :settings_cadence_test,
      default: :weekly
    )
    refute RecordingStudioNotifications::Preference.enabled_for?(
      recipient: @user,
      notification_type: :settings_cadence_test,
      channel: :in_app,
      default: true
    )
  end

  test "settings persist none when no channel is required" do
    patch "/notifications/settings/settings_cadence_test", params: { channels: [""] }

    assert_redirected_to "/notifications/settings"
    refute RecordingStudioNotifications::Preference.enabled_for?(
      recipient: @user,
      notification_type: :settings_cadence_test,
      channel: :in_app,
      default: true
    )

    follow_redirect!
    assert_includes response.body, "None · Weekly"

    get "/notifications/settings/settings_cadence_test/edit"

    assert_select "input[type=checkbox][name='channels[]'][value=in_app][checked]", count: 0

    assert_no_difference -> { RecordingStudioNotifications::Notification.where(recipient: @user).count } do
      result = RecordingStudioNotifications.notify(
        params: { text: "None selected" },
        notification_type: :settings_cadence_test,
        recipient: @user,
        idempotency_key: "settings-none-#{SecureRandom.uuid}"
      )
      assert_nil result
    end
  end

  test "settings can turn an optional in_app channel back on" do
    patch "/notifications/settings/settings_cadence_test", params: { channels: [""] }

    assert_redirected_to "/notifications/settings"
    refute RecordingStudioNotifications::Preference.enabled_for?(
      recipient: @user,
      notification_type: :settings_cadence_test,
      channel: :in_app,
      default: true
    )

    patch "/notifications/settings/settings_cadence_test", params: { channels: ["in_app"] }

    assert_redirected_to "/notifications/settings"
    assert RecordingStudioNotifications::Preference.enabled_for?(
      recipient: @user,
      notification_type: :settings_cadence_test,
      channel: :in_app,
      default: false
    )
  end

  test "settings persist an allowed cadence override independently of channels" do
    patch "/notifications/settings/settings_cadence_test", params: { cadence: "daily" }

    assert_redirected_to "/notifications/settings"
    assert_equal :daily, RecordingStudioNotifications::Preference.cadence_for(
      recipient: @user,
      notification_type: :settings_cadence_test,
      default: :weekly
    )
    assert_nil RecordingStudioNotifications::Preference.find_by(
      recipient: @user,
      notification_type: "settings_cadence_test",
      channel: :in_app
    )
  end

  test "unknown and generic notification types are not editable" do
    get "/notifications/settings/not_a_real_type/edit"
    assert_response :not_found

    get "/notifications/settings/generic/edit"
    assert_response :not_found

    patch "/notifications/settings/generic", params: { channels: ["in_app"] }
    assert_response :not_found
  end
end
