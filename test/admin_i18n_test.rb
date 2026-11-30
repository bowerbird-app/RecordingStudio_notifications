# frozen_string_literal: true

require "test_helper"

class AdminI18nTest < Minitest::Test
  Copy = RecordingStudioNotifications::Copy

  def test_admin_scope_and_status_cell_labels_use_literal_english
    I18n.with_locale(:en) do
      assert_equal "All notifications", Copy.t("admin.all_notifications.title")
      assert_equal "Root-scoped and global notification overview", Copy.t("admin.all_notifications.subtitle")
      assert_equal "Notifications", Copy.t("admin.all_notifications.summary")
      assert_equal "Open notifications table", Copy.t("admin.all_notifications.open_table")
      assert_equal "Type", Copy.t("admin.all_notifications.columns.type")
      assert_equal "Scope", Copy.t("admin.all_notifications.columns.scope")
      assert_equal "Root", Copy.t("admin.all_notifications.scope.root")
      assert_equal "Global", Copy.t("admin.all_notifications.scope.global")
      assert_equal "Read", Copy.t("admin.all_notifications.status.read")
      assert_equal "Unread", Copy.t("admin.all_notifications.status.unread")
      assert_equal "-", Copy.t("admin.all_notifications.actor.none")
      assert_equal "Failed deliveries", Copy.t("admin.failed_deliveries.title")
      assert_equal "Sends that are still failed", Copy.t("admin.failed_deliveries.subtitle")
      assert_equal "Failed", Copy.t("admin.failed_deliveries.summary")
      assert_equal "Sends that are still failed. A later success drops off.", Copy.t("admin.failed_deliveries.info")
      assert_equal "Other", Copy.t("admin.failed_deliveries.other")
      assert_equal "-", Copy.t("admin.failed_deliveries.recipient.none")
      assert_equal "-", Copy.t("admin.failed_deliveries.error.none")
      assert_equal "Notifications over time", Copy.t("admin.notifications_over_time.title")
      assert_equal "Top notification types", Copy.t("admin.top_notification_types.title")
      assert_equal "Read rate", Copy.t("admin.read_rate.title")
      assert_equal "42%", Copy.t("admin.read_rate.value", rate: 42)
      assert_equal "Deliveries by channel", Copy.t("admin.deliveries_by_channel.title")
      assert_equal "Notification activity", Copy.t("admin.notification_activity.title")
      assert_equal "Day", Copy.t("admin.notification_activity.columns.day")
      assert_equal "Notification types", Copy.t("admin.notification_types.title")
      assert_equal "Open", Copy.t("admin.notification_types.open")
      assert_equal "Type", Copy.t("admin.all_notifications.filters.type")
    end
  end

  def test_admin_screen_source_calls_copy_for_chrome
    source = File.read(File.expand_path("../lib/recording_studio_notifications/admin/all_notifications_screen.rb", __dir__))
    section = File.read(File.expand_path("../lib/recording_studio_notifications/admin/all_notifications_section.rb", __dir__))
    failed = File.read(File.expand_path("../lib/recording_studio_notifications/admin/failed_deliveries_screen.rb", __dir__))
    chart = File.read(File.expand_path("../lib/recording_studio_notifications/admin/failed_deliveries_chart.rb", __dir__))
    widget = File.read(File.expand_path("../lib/recording_studio_notifications/admin/failed_deliveries_widget.rb", __dir__))

    assert_includes source, 'Copy.t("admin.all_notifications.title"'
    assert_includes source, 'Copy.t("admin.all_notifications.subtitle"'
    assert_includes source, 'Copy.t("admin.all_notifications.summary"'
    assert_includes source, 'Copy.t("admin.all_notifications.scope.root"'
    assert_includes source, 'Copy.t("admin.all_notifications.status.read"'
    assert_includes section, 'Copy.t("admin.all_notifications.open_table"'
    assert_includes section, "FailedDeliveriesChart::WIDGET_KEY"
    assert_includes section, "FailedDeliveriesChart::SCREEN_KEY"
    refute_includes section, "style: :primary"
    refute_includes section, "See the chart"
    refute_includes section, "failed_deliveries.open"
    assert_includes failed, 'Copy.t("admin.failed_deliveries.title"'
    refute_includes failed, "widget FailedDeliveriesChart::WIDGET_KEY"
    assert_includes failed, "preload(notification: :recipient)"
    assert_includes failed, "recipient.respond_to?(:email)"
    assert_includes failed, "FailedDeliveriesChart.screen_series"
    assert_includes chart, "FailedDeliveriesScreenChart.series"
    assert_includes failed, "filter_presentation :inline"
    assert_includes failed, "filter :date_range"
    assert_includes failed, "filter :group_by, values: %i[hour day week month year], default: :day"
    assert_includes failed, "filter :channel"
    assert_includes failed, "filter :kind"
    refute_includes failed, "filter :status"
    date_range_at = failed.index("filter :date_range")
    group_by_at = failed.index("filter :group_by")
    assert date_range_at
    assert group_by_at
    assert_operator date_range_at, :<, group_by_at
    assert_includes widget, "FailedDeliveriesChart.series"
    assert_includes source, 'title: "Type"'
    refute_includes source, 'title "All notifications"'
    refute_includes section, 'text: "Open notifications table"'
  end
end
