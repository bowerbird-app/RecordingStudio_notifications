# frozen_string_literal: true

require "test_helper"
require "devise/test/integration_helpers"

class NotificationSettingsAdminBadgeTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @user = User.create!(
      email: "settings-badge-#{SecureRandom.uuid}@example.test",
      password: "Password123!",
      password_confirmation: "Password123!"
    )
    grant_admin_root_view!(@user)
    sign_in @user
  end

  test "settings tags admin types and leaves user types unmarked" do
    get "/notifications/settings"

    assert_response :success
    assert_includes response.body, "System announcement"
    assert_includes response.body, "Page comment"
    assert_select "a[href='/notifications/settings/system_announcement/edit'] + .flat-pack-list-item-trailing" do
      assert_select "span", text: "Admin"
    end
    assert_select "a[href='/notifications/settings/page_comment/edit'] + .flat-pack-list-item-trailing" do
      refute_select "span", text: "Admin"
    end
    assert_select "a[href='/notifications/settings/system_announcement/edit'][data-modal-id]"
    assert_select "a[href='/notifications/settings/page_comment/edit'][data-modal-id]"
  end

  test "opening an admin type still uses the settings edit page" do
    get "/notifications/settings/system_announcement/edit"

    assert_response :success
    assert_select "h1", text: "System announcement"
  end
end
