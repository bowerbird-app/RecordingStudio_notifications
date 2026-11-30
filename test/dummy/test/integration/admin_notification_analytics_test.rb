# frozen_string_literal: true

require "test_helper"
require "cgi"
require "json"
require "devise/test/integration_helpers"

class AdminNotificationAnalyticsTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    load Rails.root.join("db/seeds.rb")
    @user = User.find_by!(email: "admin@admin.com")
    sign_in @user
  end

  test "all notifications section renders the analytics widgets" do
    get "/admin/sections/all_notifications"

    assert_response :success
    assert_includes response.body, 'data-recording-studio-default-layout="true"'
    assert_includes response.body, "avatar-group"
    refute_includes response.body, "Access ("
    assert_includes response.body, "Notifications over time"
    assert_includes response.body, "Top notification types"
    assert_includes response.body, "Read rate"
    assert_includes response.body, "Deliveries by channel"
    assert_includes response.body, "Notification activity"
    assert_includes response.body, "Notification types"
    refute_includes response.body, "translation missing"

    get "/admin/sections/all_notifications/widgets/#{RecordingStudioNotifications::Admin::Analytics::OVER_TIME_WIDGET_KEY}"

    assert_response :success
    assert_chart_series(response.body)

    get "/admin/sections/all_notifications/widgets/#{RecordingStudioNotifications::Admin::Analytics::OVER_TIME_WIDGET_KEY}",
        params: { preset_key: "last_7_days" }

    assert_response :success
    assert_includes response.body, "Last 7 days"
  end

  test "notification activity screen renders the chart, filters, and daily table" do
    get "/admin/screens/recording_studio_notifications_notification_activity"

    assert_response :success
    assert_includes response.body, "Notification activity"
    assert_includes response.body, "Notifications created each day"
    assert_includes response.body, ">Day<"
    assert_includes response.body, ">Series<"
    assert_includes response.body, ">Count<"
    assert_includes response.body, "By type"
    assert_includes response.body, "By channel"
    refute_includes response.body, "translation missing"

    get "/admin/screens/recording_studio_notifications_notification_activity",
        params: { split: "type" },
        headers: { "Turbo-Frame" => "screen-chart" }

    assert_response :success
    assert_chart_series(response.body)
    assert_includes response.body, "Workspace change"
  end

  test "notification types screen links each type to the filtered notifications table" do
    get "/admin/screens/recording_studio_notifications_notification_types"

    assert_response :success
    assert_includes response.body, "Notification types"
    assert_includes response.body, "How each type is landing"
    assert_includes response.body, ">Total<"
    assert_includes response.body, ">Read rate<"
    assert_includes response.body, ">Failure rate<"
    assert_includes response.body, ">Last sent<"
    refute_includes response.body, "translation missing"

    get "/admin/screens/recording_studio_notifications_notification_types",
        headers: { "Turbo-Frame" => "screen-table" }

    assert_response :success
    assert_includes response.body, "Workspace change"
    assert_includes response.body, "notification_type=workspace_change"
    refute_includes response.body, "translation missing"

    get "/admin/screens/recording_studio_notifications_all_notifications",
        params: { notification_type: "system_announcement" },
        headers: { "Turbo-Frame" => "screen-table" }

    assert_response :success
    assert_includes response.body, "down tonight"
    refute_includes response.body, "Riley mentioned you just now"
  end

  private

  def assert_chart_series(html)
    body = CGI.unescapeHTML(html)
    match = body.match(/data-flat-pack--chart-series-value="(\[\{.*\}\])"/m)
    assert match, "expected a Flatpack chart series payload"

    series = JSON.parse(match[1])
    assert_kind_of Array, series
    refute_empty series
    series.each do |line|
      assert line["name"].present?
      line.fetch("data").each do |point|
        assert_kind_of Hash, point
        assert point.key?("x")
        assert_kind_of Numeric, point["y"]
      end
    end
    assert series.any? { |line| line["data"].any? { |point| point["y"].to_i.positive? } }
  end
end
