# frozen_string_literal: true

require "application_system_test_case"

class NotificationSettingsAdminBadgeSystemTest < ApplicationSystemTestCase
  setup do
    @user = User.create!(
      email: "settings-badge-system-#{SecureRandom.uuid}@example.test",
      password: "Password123!",
      password_confirmation: "Password123!"
    )
    grant_admin_root_view!(@user)
    login_as @user, scope: :user
  end

  test "admin rows show the Admin badge and still open the settings dialog" do
    visit "/notifications/settings"

    assert_text "System announcement"
    assert_text "Page comment"
    within("a[href='/notifications/settings/system_announcement/edit']") do
      assert_text "Admin"
    end
    within("a[href='/notifications/settings/page_comment/edit']") do
      assert_no_text "Admin"
    end

    click_link "System announcement"
    assert_selector "[role='dialog']", text: "Channels"
    assert_current_path "/notifications/settings"
  end
end
