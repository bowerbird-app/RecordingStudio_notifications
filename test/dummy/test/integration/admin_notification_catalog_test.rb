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
    table = nil
    assert_no_difference -> { RecordingStudioNotifications::Delivery.count } do
      get CATALOG_PATH

      assert_response :success
      assert_includes response.body, "Notification catalog"
      assert_includes response.body, "What each notification says, and when it goes out"
      assert_includes response.body, "Language"

      table = catalog_pages
    end

    ["Type", "Audience", "When it&#39;s sent", "Title", "Body", "Channels", "Cadence"].each do |header|
      assert_includes table, ">#{header}<"
    end
    assert_includes table, "Generic notification"
    assert_includes table, "Workspace change"
    assert_includes table, "System announcement"
    assert_includes table, ">Admin<"
    assert_includes table, ">User<"
    assert_includes table, "Ada commented on Getting Started"
    assert_includes table, "Sent when someone comments on a page you can see."
    refute_includes table, "translation missing"
  end

  test "the language filter switches the preview to French" do
    table = catalog_pages(locale: "fr")

    assert_includes table, "Ada a commenté Getting Started"
    assert_includes table, "Ada a écrit : Can we add a screenshot here?"
    assert_includes table, "Envoyée quand quelqu’un commente une page que vous pouvez voir."
    refute_includes table, "Ada commented on Getting Started"
  end

  private

  # The catalog pages 50 types at a time, in key order. Other tests register
  # types into the same process, so a product type can fall off the first page.
  def catalog_pages(locale: nil)
    params = {}
    params[:locale] = locale if locale
    path = CATALOG_PATH
    pages = []

    20.times do
      get path, params: params, headers: { "Turbo-Frame" => "screen-table" }
      assert_response :success
      pages << response.body
      next_url = response.body[/data-flat-pack--pagination-infinite-url-value="([^"]+)"/, 1]
      break if next_url.blank?

      path = CGI.unescapeHTML(next_url)
      params = {}
    end

    pages.join("\n")
  end
end
