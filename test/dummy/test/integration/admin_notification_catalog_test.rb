# frozen_string_literal: true

require "test_helper"
require "devise/test/integration_helpers"

class AdminNotificationCatalogTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  CATALOG_PATH = "/admin/screens/recording_studio_notifications_notification_catalog"

  setup do
    load Rails.root.join("db/seeds.rb")
    sign_in User.find_by!(email: "admin@admin.com")
  end

  test "the all notifications section links to the catalog" do
    get "/admin/sections/all_notifications"

    assert_response :success
    assert_includes response.body, "Notification catalog"
    assert_includes response.body, CATALOG_PATH
  end

  test "the catalog renders its chrome, language filter, and columns without sending anything" do
    assert_no_difference -> { RecordingStudioNotifications::Delivery.count } do
      get CATALOG_PATH

      assert_response :success
      assert_includes response.body, "Notification catalog"
      assert_includes response.body, "What each notification says, and when it goes out"
      assert_includes response.body, "Language"

      get CATALOG_PATH, headers: { "Turbo-Frame" => "screen-table" }
    end

    assert_response :success
    ["Type", "When it&#39;s sent", "Title", "Body", "Channels", "Cadence"].each do |header|
      assert_includes response.body, ">#{header}<"
    end
    assert_includes response.body, "Generic notification"
    assert_includes response.body, "Workspace change"
    refute_includes response.body, "translation missing"
  end
end
