# frozen_string_literal: true

require "test_helper"

class NotificationAnalyticsTest < ActiveSupport::TestCase
  Analytics = RecordingStudioNotifications::Admin::Analytics

  setup do
    @staff = User.create!(
      email: "analytics-#{SecureRandom.hex(4)}@example.com",
      password: "Password",
      password_confirmation: "Password"
    )
    @recipient = User.create!(
      email: "analytics-recipient-#{SecureRandom.hex(4)}@example.com",
      password: "Password",
      password_confirmation: "Password"
    )
    Current.actor = @staff
  end

  teardown do
    Current.actor = nil
  end

  test "widget presets cover 7, 30, and 90 days and default to 30" do
    seven = Analytics.widget_range(admin_context(preset: :last_7_days))
    thirty = Analytics.widget_range(admin_context)
    ninety = Analytics.widget_range(admin_context(preset: :last_90_days))

    assert_equal :last_30_days, Analytics.preset_key(admin_context)
    assert_equal :last_7_days, Analytics.preset_key(admin_context(params: { preset_key: "last_7_days" }))
    assert_equal 7, day_span(seven)
    assert_equal 30, day_span(thirty)
    assert_equal 90, day_span(ninety)
    assert_equal Date.current, thirty.end.to_date

    recent = stamp(:mention, 2)
    middle = stamp(:mention, 20)
    older = stamp(:system_announcement, 60)

    assert seven.cover?(recent.created_at)
    refute seven.cover?(middle.created_at)
    assert thirty.cover?(middle.created_at)
    refute thirty.cover?(older.created_at)
    assert ninety.cover?(older.created_at)
  end

  test "notifications over time matches the metrics window and the notification count" do
    stamp(:mention, 1, read: true)
    stamp(:system_announcement, 3)
    context = admin_context
    range = Analytics.widget_range(context)

    assert_equal notification_count(range), Analytics.over_time_total(context)
    series = Analytics.over_time_series(context)
    assert_equal ["Notifications"], series.map { |line| line[:name] }
    assert_xy(series)
    series.first[:data].each { |point| refute_match(/\A\d{4}-\d{2}-\d{2}\z/, point[:x].to_s) }
    assert_match(/%\z/, Analytics.over_time_change(context))
  end

  test "top types are the five busiest types in the range, highest first" do
    3.times { stamp(:mention, 1) }
    2.times { stamp(:page_comment, 2) }
    stamp(:system_announcement, 4)
    data = Analytics.top_types_series(admin_context).first.fetch(:data)

    assert_operator data.size, :<=, 5
    assert_equal data.map { |point| point[:y] }, data.map { |point| point[:y] }.sort.reverse
    assert_equal "Mention", data.first[:x]
    assert_xy([{ data: data }])
  end

  test "read rate is the share read in the range against the previous stretch" do
    stamp(:mention, 1, read: true)
    stamp(:mention, 2)
    context = admin_context
    range = Analytics.widget_range(context)
    scope = RecordingStudioNotifications::Notification.where(created_at: range)
    total = scope.count
    unread = scope.where(read_at: nil, cleared_at: nil).count
    expected = (((total - unread) * 100.0) / total).round

    assert_equal expected, Analytics.read_rate_percent(range)
    assert_equal "#{expected}%", Analytics.read_rate_value(context)
    assert_match(/\A[+-]\d+%\z/, Analytics.read_rate_change(context))
  end

  test "deliveries by channel count delivered and failed sends in the range" do
    notification = stamp(:mention, 1)
    notification.deliveries.create!(channel: "in_app", status: "delivered", created_at: notification.created_at)
    notification.deliveries.create!(
      channel: "email", status: "failed", error_message: "provider unavailable", created_at: notification.created_at
    )
    pending = stamp(:page_comment, 1)
    pending.deliveries.create!(channel: "in_app", status: "pending", created_at: pending.created_at)

    series = Analytics.deliveries_series(admin_context)
    assert_equal %w[Sent Failed], series.map { |line| line[:name] }
    sent = series.first[:data].to_h { |point| [point[:x], point[:y]] }
    failed = series.last[:data].to_h { |point| [point[:x], point[:y]] }
    assert_operator sent["In app"].to_i, :>=, 1
    assert_operator failed["Email"].to_i, :>=, 1
    assert_nil sent["Pending"]
  end

  test "activity rows honor type, channel, and scope and split into daily series" do
    rooted = stamp(:mention, 1, root: true)
    rooted.deliveries.create!(channel: "email", status: "delivered", created_at: rooted.created_at)
    global = stamp(:system_announcement, 2)
    global.deliveries.create!(channel: "in_app", status: "failed", error_message: "nope", created_at: global.created_at)

    context = admin_context(params: { "scope" => "global", "date_range_preset" => "last_30_days" })
    totals = Analytics.activity_totals(context)
    range = Analytics.screen_range(context)
    expected = RecordingStudioNotifications::Notification.where(root_recording_id: nil, created_at: range).count

    assert_equal expected, totals[:value]
    assert totals[:previous_value]
    refute Analytics.activity_rows(context).any? { |row| row.series == "Mention" }

    split = admin_context(params: { "split" => "type", "date_range_preset" => "last_30_days" })
    names = Analytics.activity_chart(split).map { |line| line[:name] }
    assert_includes names, "Mention"
    assert_includes names, "System announcement"
    assert_xy(Analytics.activity_chart(split))

    channels = admin_context(params: { "split" => "channel", "channel" => "email" })
    positive = Analytics.activity_rows(channels).select { |row| row.amount.positive? }.map(&:series).uniq
    assert_equal ["Email"], positive

    table = Analytics.activity_table(admin_context)
    assert_kind_of RecordingStudioNotifications::Admin::DayRows, table
    assert_same table, table.where(created_at: Time.current.all_day)
  end

  test "type rows sort by total and link to all notifications filtered by type" do
    read = stamp(:mention, 1, read: true)
    read.deliveries.create!(channel: "email", status: "failed", error_message: "provider unavailable")
    stamp(:mention, 2)
    stamp(:system_announcement, 3)

    rows = Analytics.type_rows
    assert_equal rows.map(&:total), rows.map(&:total).sort.reverse
    mention = rows.find { |row| row.notification_type == "mention" }
    total = RecordingStudioNotifications::Notification.where(notification_type: "mention").count
    unread = RecordingStudioNotifications::Notification.unread.where(notification_type: "mention").count

    assert_equal total, mention.total
    assert_equal unread, mention.unread
    assert_equal "#{(((total - unread) * 100.0) / total).round}%", mention.read_rate
    assert_match(/%\z/, mention.failure_rate)
    assert mention.last_sent
    url = Analytics.type_screen_url(mention, admin_context)
    assert_includes url, "/screens/#{Analytics::ALL_NOTIFICATIONS_SCREEN_KEY}"
    assert_includes url, "notification_type=mention"
  end

  test "admin registers the analytics widgets and screens on all notifications" do
    section = RecordingStudioNotifications::Admin::AllNotificationsSection

    assert_equal Analytics::OVER_TIME_WIDGET_KEY, RecordingStudioNotifications::Admin::NotificationsOverTimeWidget.key
    options = RecordingStudioNotifications::Admin::NotificationsOverTimeWidget.chart_options.call(nil)
    assert_equal(-45, options.dig(:xaxis, :labels, :rotate))
    assert_includes section.widget_keys, Analytics::OVER_TIME_WIDGET_KEY
    assert_includes section.widget_keys, Analytics::TOP_TYPES_WIDGET_KEY
    assert_includes section.widget_keys, Analytics::READ_RATE_WIDGET_KEY
    assert_includes section.widget_keys, Analytics::DELIVERIES_WIDGET_KEY
    assert section.links.any? { |link| link.name == :notification_activity }
    assert section.links.any? { |link| link.name == :notification_types }
    section.links.each do |link|
      style = link.respond_to?(:style) ? link.style : link.instance_variable_get(:@style)
      refute_equal :primary, style
    end
    assert_equal(
      RecordingStudioNotifications::Admin::NotificationActivityScreen,
      RecordingStudioAdmin.screen_for(Analytics::ACTIVITY_SCREEN_KEY)
    )
    assert_equal(
      RecordingStudioNotifications::Admin::NotificationTypesScreen,
      RecordingStudioAdmin.screen_for(Analytics::TYPES_SCREEN_KEY)
    )
    assert_equal(
      RecordingStudioNotifications::Admin::ReadRateWidget,
      RecordingStudioAdmin.widget_for(Analytics::READ_RATE_WIDGET_KEY)
    )

    filter = RecordingStudioNotifications::Admin::AllNotificationsScreen.filters.find { |item| item.key == :notification_type }
    relation = RecordingStudioNotifications::Admin::AllNotificationsScreen.query.call(nil)
    filtered = filter.apply(relation, "system_announcement", nil)
    assert filtered.all? { |row| row.notification_type == "system_announcement" }
  end

  private

  def admin_context(params: {}, preset: nil)
    context = RecordingStudioAdmin::Context.new(current_actor: @staff, params: params)
    return context unless preset

    context.with_widget_params(preset_key: preset)
  end

  def stamp(type, days_ago, read: false, root: false)
    created_at = Time.zone.now.beginning_of_day - days_ago.days + 12.hours
    notification = RecordingStudioNotifications::Notification.create!(
      title_key: "dummy.notifications.literal.title",
      params: { text: "#{type} #{SecureRandom.hex(4)}" },
      notification_type: type,
      recipient: @recipient,
      actor: @staff,
      root_recording: (root ? admin_root : nil),
      read_at: (read ? created_at : nil)
    )
    notification.update_columns(created_at: created_at, updated_at: created_at)
    notification
  end

  def admin_root
    @admin_root ||= RecordingStudio.create_root_recording!(AdminRoot.first_or_create!, actor: @staff)
  end

  def day_span(range)
    (range.end.to_date - range.begin.to_date).to_i
  end

  def notification_count(range)
    RecordingStudioNotifications::Notification.where(created_at: range).count
  end

  def assert_xy(series)
    series.each do |line|
      line[:data].each do |point|
        assert point.key?(:x)
        assert_kind_of Numeric, point[:y]
      end
    end
  end
end
