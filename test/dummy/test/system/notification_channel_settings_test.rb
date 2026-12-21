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

  test "unchecking every optional channel stays off after reload and a later choice replaces it" do
    visit "/notifications/settings/page_comment/edit"

    uncheck "In app"
    click_button "Save settings"
    assert_text "Notification preferences updated."
    assert_text "None · Daily"

    visit "/notifications/settings/page_comment/edit"
    assert_unchecked_field "In app"
    assert_unchecked_field "Email"

    check "Email"
    click_button "Save settings"
    assert_text "Notification preferences updated."
    assert_channel_enabled :email
    refute_channel_enabled :in_app

    visit "/notifications/settings/page_comment/edit"
    uncheck "Email"
    click_button "Save settings"
    assert_text "Notification preferences updated."
    refute_channel_enabled :email
    refute_channel_enabled :in_app
    assert_empty ActionMailer::Base.deliveries
    assert_equal 0, RecordingStudioNotifications::Notification.where(recipient: @user).count
  end

  private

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
