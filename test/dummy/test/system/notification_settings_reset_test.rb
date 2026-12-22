# frozen_string_literal: true

require "application_system_test_case"

class NotificationSettingsResetTest < ApplicationSystemTestCase
  setup do
    @user = User.create!(
      email: "settings-reset-system-#{SecureRandom.uuid}@example.test",
      password: "Password123!",
      password_confirmation: "Password123!"
    )
    login_as @user, scope: :user
  end

  test "reset to defaults restores channel and frequency choices" do
    visit "/notifications/settings"
    click_link "Page comment"
    assert_selector "[role='dialog']", text: "Channels"
    assert_current_path "/notifications/settings"

    check "Email"
    find("select[name='cadence']").select("Instant")
    click_button "Save settings"
    assert_text "Notification preferences updated."
    assert_text "In app, Email · Instant"
    assert_current_path "/notifications/settings"
    assert_no_selector "[role='dialog']"

    accept_confirm "Reset these notification settings to the defaults?" do
      within("header") { click_link "Reset to defaults" }
    end
    assert_text "Notification settings reset."
    assert_text "In app · Daily"
    assert_equal 0, RecordingStudioNotifications::Preference.where(
      recipient: @user,
      notification_type: "page_comment"
    ).count
  end
end
