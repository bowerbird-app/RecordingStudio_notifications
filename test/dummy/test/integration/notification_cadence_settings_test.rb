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
    sign_in @user
  end

  test "settings render selectable and required notification cadence guidance" do
    assert RecordingStudioNotifications.channels.registered?(:email)
    assert_equal "notifications@example.test", RecordingStudioNotificationsEmail.configuration.from

    get "/notifications/settings"

    assert_response :success
    assert_includes response.body, "Settings cadence test"
    assert_includes response.body, ">Channel</label>"
    assert_includes response.body, ">Frequency</label>"
    refute_includes response.body, "Change notification cadence."
    refute_includes response.body, "This cadence is required for required settings cadence test."
    assert_includes response.body, "mt-3 grid gap-4 md:grid-cols-2"
    assert_includes response.body, "rsn-settings-type-list flex flex-col gap-10"
    assert_includes response.body, "rsn-settings-type-row border-b border-[var(--surface-border-color)] pb-10 last:border-b-0 last:pb-0"
    assert_includes response.body, ".rsn-settings-type-list"
    assert_includes response.body, "gap: 2.5rem"
    assert_includes response.body, ".rsn-settings-type-row"
    assert_includes response.body, "padding-bottom: 2.5rem"
    assert_includes response.body, ".rsn-settings-type-row:last-child"
    assert_includes response.body, "padding-bottom: 0"
    assert_includes response.body, "border-bottom: 0"
    assert_includes response.body, "border border-[var(--surface-border-color)]"
    assert_includes response.body, "cadences[settings_cadence_test]"
    assert_includes response.body, 'name="cadences[required_settings_cadence_test]"'
    settings_section = response.body[/Settings cadence test.*?<\/section>/m, 0]
    assert settings_section
    optional_chip = Nokogiri::HTML.fragment(settings_section).at_css("[data-flat-pack--select-target='chipsContainer'] [data-value='in_app']")
    assert optional_chip&.at_css("[data-action*='removeChip']")
    assert_includes settings_section, 'value="__none__"'
    refute_includes settings_section, 'disabled="disabled" data-action="flat-pack--select#toggle"'
    refute_includes settings_section, 'name="preferences[settings_cadence_test][]" value="in_app" disabled'
    assert_includes response.body, 'value="daily" selected="selected">Daily</option>'
    assert_includes settings_section, 'value="individual">Instant</option>'
    refute_includes settings_section, ">Individual</option>"
    required_section = response.body[/Required settings cadence test.*?<\/section>/m, 0]
    assert required_section
    assert_required_channel_chip required_section, "required_settings_cadence_test"
    assert_includes required_section, 'disabled="disabled" data-action="flat-pack--select#toggle"'

    system_section = settings_section("system_announcement")
    assert system_section, "expected a settings section for system_announcement"
    assert_required_channel_chip system_section, "system_announcement"
    assert_includes system_section, 'role="option"'
    assert_includes system_section, 'data-value="email"'
    refute_match(/role="option"[^>]*data-value="in_app"/, system_section)
    refute_match(/data-value="in_app"[^>]*role="option"/, system_section)
    refute_includes system_section, 'disabled="disabled" data-action="flat-pack--select#toggle"'
  end

  test "settings persist none when no channel is required" do
    patch "/notifications/settings", params: {
      preferences: { settings_cadence_test: ["__none__"] }
    }

    assert_redirected_to "/notifications/settings"
    refute RecordingStudioNotifications::Preference.enabled_for?(
      recipient: @user,
      notification_type: :settings_cadence_test,
      channel: :in_app,
      default: true
    )

    follow_redirect!
    hidden_none = Nokogiri::HTML(response.body).css("input[type='hidden']").find do |input|
      input["name"] == "preferences[settings_cadence_test][]" && input["value"] == "__none__"
    end
    assert hidden_none, "expected None to stay selected after reload"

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
    patch "/notifications/settings", params: {
      preferences: { settings_cadence_test: ["__none__"] }
    }

    assert_redirected_to "/notifications/settings"
    refute RecordingStudioNotifications::Preference.enabled_for?(
      recipient: @user,
      notification_type: :settings_cadence_test,
      channel: :in_app,
      default: true
    )

    patch "/notifications/settings", params: {
      preferences: { settings_cadence_test: ["in_app"] }
    }

    assert_redirected_to "/notifications/settings"
    assert RecordingStudioNotifications::Preference.enabled_for?(
      recipient: @user,
      notification_type: :settings_cadence_test,
      channel: :in_app,
      default: false
    )
  end

  test "settings persist an allowed cadence override independently of channels" do
    patch "/notifications/settings", params: {
      cadences: { settings_cadence_test: "daily" }
    }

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

  private

  def settings_section(type_key)
    document = Nokogiri::HTML(response.body)
    document.css("section").find do |section|
      section.at_css("[name='preferences[#{type_key}]'], [name='cadences[#{type_key}]']")
    end&.to_html
  end

  def assert_required_channel_chip(section, type_key)
    document = Nokogiri::HTML.fragment(section)
    select = document.at_css("[data-controller~='flat-pack--select']")
    container = select.at_css("[data-flat-pack--select-target='chipsContainer']")
    chip = container.at_css("[data-required-channel='in_app']")
    assert chip, "expected a locked in_app chip inside the select for #{type_key}"
    assert_equal "chip", chip["data-flat-pack--select-target"]
    assert_equal "in_app", chip["data-value"]
    assert_includes chip.text, "In app"
    assert_nil chip.at_css("[data-action*='removeChip']")
    assert select.at_css("input[type='hidden'][value='in_app']")
    assert_nil document.at_css("[role='option'][data-value='in_app']")
  end
end