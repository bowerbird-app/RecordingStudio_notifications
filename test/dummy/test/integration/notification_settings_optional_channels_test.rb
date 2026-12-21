# frozen_string_literal: true

require "test_helper"
require "devise/test/integration_helpers"

class NotificationSettingsOptionalChannelsTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @user = User.create!(
      email: "settings-optional-#{SecureRandom.uuid}@example.test",
      password: "Password123!",
      password_confirmation: "Password123!"
    )
    @original_auto = RecordingStudioNotifications.configuration.auto_default_channels
    @original_overrides = RecordingStudioNotifications.configuration.default_channel_overrides
    sign_in @user
  end

  teardown do
    RecordingStudioNotifications.configuration.auto_default_channels = @original_auto
    RecordingStudioNotifications.configuration.default_channel_overrides = @original_overrides
  end

  test "settings hide unregistered optional channels and ignore writes for them" do
    register_type(
      :settings_optional_push,
      default_channels: %i[in_app ghost_push],
      available_channels: %i[in_app ghost_push]
    )

    get "/notifications/settings"

    assert_response :success
    section = response.body[/settings_optional_push.*?<\/section>/m, 0]
    assert section
    assert_includes section, 'value="in_app"'
    refute_includes section, 'value="ghost_push"'

    patch "/notifications/settings", params: {
      preferences: { settings_optional_push: %w[in_app ghost_push] }
    }

    assert_redirected_to "/notifications/settings"
    refute RecordingStudioNotifications::Preference.exists?(
      recipient: @user,
      notification_type: "settings_optional_push",
      channel: "ghost_push"
    )
    assert RecordingStudioNotifications::Preference.enabled_for?(
      recipient: @user,
      notification_type: :settings_optional_push,
      channel: :in_app,
      default: false
    )
  end

  test "settings hide a type whose remaining channels are unregistered" do
    register_type(
      :settings_push_only,
      default_channels: [ :ghost_push ],
      available_channels: [ :ghost_push ]
    )

    get "/notifications/settings"

    assert_response :success
    refute_includes response.body, "preferences[settings_push_only]"
  end

  test "settings select auto default channels until a preference is saved" do
    register_push_adapter
    RecordingStudioNotifications.configuration.auto_default_channels = [ :push ]
    register_type(
      :settings_auto_push,
      default_channels: [ :in_app ],
      available_channels: %i[in_app push]
    )

    get "/notifications/settings"

    assert_response :success
    section = response.body[/settings_auto_push.*?<\/section>/m, 0]
    assert section
    assert_includes section, 'value="push"'
    assert_includes section, 'name="preferences[settings_auto_push][]" value="in_app"'
    assert_includes section, 'name="preferences[settings_auto_push][]" value="push"'

    RecordingStudioNotifications::Preference.set!(
      recipient: @user,
      notification_type: :settings_auto_push,
      channel: :push,
      enabled: false
    )

    get "/notifications/settings"

    section = response.body[/settings_auto_push.*?<\/section>/m, 0]
    assert_includes section, 'name="preferences[settings_auto_push][]" value="in_app"'
    refute_includes section, 'name="preferences[settings_auto_push][]" value="push"'
  end

  private

  def register_type(key, default_channels:, available_channels:)
    RecordingStudioNotifications.notification_types.register(
      key,
      title_key: "dummy.notifications.literal.title",
      body_key: "dummy.notifications.literal.sentence",
      trigger_key: "recording_studio.notifications.types.generic.trigger",
      params: %i[text],
      sample_params: { text: "Sample" },
      label_key: "recording_studio.notifications.types.generic.label",
      scope: :global,
      default_channels: default_channels,
      available_channels: available_channels,
      allowed_cadences: [ :individual ],
      default_cadence: :individual
    )
  end

  def register_push_adapter
    return if RecordingStudioNotifications.channels.registered?(:push)

    adapter = Object.new
    adapter.define_singleton_method(:deliver) { |notification:, delivery:| delivery.mark_delivered! }
    RecordingStudioNotifications.channels.register(:push, adapter)
  end
end
