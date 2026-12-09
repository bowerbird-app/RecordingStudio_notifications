# frozen_string_literal: true

require "application_system_test_case"

class NotificationChannelSettingsTest < ApplicationSystemTestCase
  setup do
    @user = User.create!(
      email: "channel-settings-#{SecureRandom.uuid}@example.test",
      password: "Password123!",
      password_confirmation: "Password123!"
    )
    @original_adapters = {}
    stub_delivery!
    ActionMailer::Base.deliveries.clear
    login_as @user, scope: :user
  end

  teardown do
    @original_adapters.each do |channel, adapter|
      RecordingStudioNotifications.channels.register(channel, adapter)
    end
  end

  test "none stays selected after reload and a later channel choice replaces it" do
    visit "/notifications/settings"
    section = channel_section("Page comment")

    choose_channel(section, "Email")
    assert_visible_channels section, "In app", "Email"

    choose_channel(section, "None")
    assert_visible_channels section, "None"
    close_channel_select(section)

    click_button "Save"
    assert_text "Notification preferences updated."

    visit "/notifications/settings"
    section = channel_section("Page comment")
    assert_visible_channels section, "None"

    choose_channel(section, "Email")
    assert_visible_channels section, "Email"
    close_channel_select(section)

    click_button "Save"
    assert_text "Notification preferences updated."
    assert_channel_enabled :email
    refute_channel_enabled :in_app

    visit "/notifications/settings"
    section = channel_section("Page comment")
    assert_visible_channels section, "Email"
    section.find("[data-flat-pack--select-target='chip'][data-value='email'] [aria-label='Remove Email']").click
    assert_not section.find("[data-flat-pack--select-target='chip'][data-value='email']", visible: :all).visible?

    click_button "Save"
    assert_text "Notification preferences updated."
    refute_channel_enabled :email
    refute_channel_enabled :in_app
    assert_empty ActionMailer::Base.deliveries
    assert_equal 0, RecordingStudioNotifications::Notification.where(recipient: @user).count
  end

  private

  def channel_section(label)
    section = find("h2", exact_text: label).ancestor("section")
    scroll_to(section)
    section
  end

  def choose_channel(section, label)
    select = section.find("[data-controller~='flat-pack--select']")
    trigger = select.find("[data-flat-pack--select-target='trigger']")
    trigger.click unless trigger["aria-expanded"] == "true"
    select.find("[role='option']", exact_text: label).click
  end

  def close_channel_select(section)
    trigger = section.find("[data-flat-pack--select-target='trigger']")
    trigger.click if trigger["aria-expanded"] == "true"
  end

  def assert_visible_channels(section, *labels)
    expected = labels.to_h { |label| [channel_value(label), label] }
    %w[__none__ in_app email].each do |value|
      chip = section.find("[data-flat-pack--select-target='chip'][data-value='#{value}']", visible: :all)
      if expected.key?(value)
        assert chip.visible?, "expected #{expected[value]} to be selected"
      else
        assert_not chip.visible?, "expected #{value} to be cleared"
      end
    end
  end

  def channel_value(label)
    { "None" => "__none__", "In app" => "in_app", "Email" => "email" }.fetch(label)
  end

  def assert_channel_enabled(channel)
    assert RecordingStudioNotifications::Preference.enabled_for?(
      recipient: @user,
      notification_type: :page_comment,
      channel: channel,
      default: false
    )
  end

  def refute_channel_enabled(channel)
    refute RecordingStudioNotifications::Preference.enabled_for?(
      recipient: @user,
      notification_type: :page_comment,
      channel: channel,
      default: true
    )
  end

  def stub_delivery!
    %i[email in_app].each do |channel|
      next unless RecordingStudioNotifications.channels.registered?(channel)

      @original_adapters[channel] = RecordingStudioNotifications.channels.fetch(channel)
      RecordingStudioNotifications.channels.register(channel, SilentNotificationDelivery.new)
    end
  end

  class SilentNotificationDelivery
    def deliver(**); end

    def deliver_rollup(**); end
  end
end
