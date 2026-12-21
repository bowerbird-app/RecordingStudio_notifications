# frozen_string_literal: true

require "test_helper"
require "devise/test/integration_helpers"

class NotificationSettingsAudienceTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @member = User.create!(
      email: "member-#{SecureRandom.uuid}@example.test",
      password: "Password123!",
      password_confirmation: "Password123!"
    )
    @staff = User.create!(
      email: "staff-#{SecureRandom.uuid}@staff.example.test",
      password: "Password123!",
      password_confirmation: "Password123!"
    )
    RecordingStudioNotifications.notification_types.register(
      :staff_terms_settings_test,
      title_key: "dummy.notifications.literal.title",
      body_key: "dummy.notifications.literal.sentence",
      trigger_key: "recording_studio.notifications.types.generic.trigger",
      params: %i[text],
      sample_params: { text: "Sample" },

      label_key: "dummy.notifications.types.staff_terms_settings_test.label",
      category: :system,
      description_key: "recording_studio.notifications.types.generic.description",
      default_channels: [:in_app],
      available_channels: [:in_app],
      visible_to: ->(recipient) { recipient.email.end_with?("@staff.example.test") }
    )
  end

  test "settings hide staff kinds from members and ignore posted preferences for them" do
    sign_in @member

    get "/notifications/settings"

    assert_response :success
    refute_includes response.body, "Staff terms"

    patch "/notifications/settings/staff_terms_settings_test", params: { channels: ["in_app"] }

    assert_response :not_found
    assert_nil RecordingStudioNotifications::Preference.find_by(
      recipient: @member,
      notification_type: "staff_terms_settings_test",
      channel: "in_app"
    )
  end

  test "settings show staff kinds to matching recipients" do
    sign_in @staff

    get "/notifications/settings"

    assert_response :success
    assert_includes response.body, "Staff terms"

    get "/notifications/settings/staff_terms_settings_test/edit"

    assert_response :success
    assert_select "h1", text: "Staff terms"
  end
end
