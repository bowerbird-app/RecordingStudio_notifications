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

  test "reset to defaults restores channel and frequency selects" do
    visit "/notifications/settings"
    section = channel_section("Page comment")

    choose_channel(section, "Email")
    close_channel_select(section)
    choose_frequency(section, "Instant")
    click_button "Save settings"
    assert_text "Notification preferences updated."

    visit "/notifications/settings"
    section = channel_section("Page comment")
    assert_visible_channels section, "In app", "Email"
    assert_equal "Instant", selected_frequency(section)

    accept_confirm "Reset these notification settings to the defaults?" do
      within("header") { click_link "Reset to defaults" }
    end
    assert_text "Notification settings reset."

    section = channel_section("Page comment")
    assert_visible_channels section, "In app"
    assert_equal "Daily", selected_frequency(section)
    assert_equal 0, RecordingStudioNotifications::Preference.where(
      recipient: @user,
      notification_type: "page_comment"
    ).count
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
    trigger.click if trigger["aria-expanded"] == "true"
  end

  def close_channel_select(section)
    trigger = section.find("[data-flat-pack--select-target='trigger']")
    trigger.click if trigger["aria-expanded"] == "true"
  end

  def choose_frequency(section, label)
    section.find("select").select(label)
  end

  def selected_frequency(section)
    section.find("select").find("option[selected]").text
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
end
