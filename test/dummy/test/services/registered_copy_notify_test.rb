# frozen_string_literal: true

require "test_helper"
require "recording_studio_notifications/test_helpers"

class RegisteredCopyNotifyTest < ActiveSupport::TestCase
  include RecordingStudioNotifications::TestHelpers

  setup do
    @recipient = User.create!(
      email: "copy-contract-#{SecureRandom.uuid}@example.test",
      password: "Password123!",
      password_confirmation: "Password123!"
    )
    @other = User.create!(
      email: "copy-contract-other-#{SecureRandom.uuid}@example.test",
      password: "Password123!",
      password_confirmation: "Password123!"
    )
    RecordingStudioNotifications.notification_types.register(
      :copy_contract,
      label_key: "dummy.notifications.types.page_comment.label",
      title_key: "dummy.notifications.types.page_comment.title",
      body_key: "dummy.notifications.types.page_comment.body",
      trigger_key: "dummy.notifications.types.page_comment.trigger",
      params: %i[name page comment],
      sample_params: { name: "Ada", page: "Getting Started", comment: "Hi" },
      scope: :global,
      default_channels: [:in_app],
      available_channels: [:in_app]
    )
    RecordingStudioNotifications.register_recipient_scope(:copy_contract_people) { User.where(id: @recipient.id) }
  end

  test "notify and notify_each store the registered keys" do
    notification = notify_copy(recipient: @recipient)
    each = RecordingStudioNotifications.notify_each(
      recipients: [@other],
      notification_type: :copy_contract,
      params: { name: "Ada", page: "Notes", comment: "Hi" },
      deliver_later: false
    ).sole

    assert_equal "dummy.notifications.types.page_comment.title", notification.title_key
    assert_equal "dummy.notifications.types.page_comment.body", notification.body_key
    assert_equal "dummy.notifications.types.page_comment.title", each.title_key
    assert_notified(:copy_contract, recipient: @recipient, params: { name: "Ada", page: "Notes" })
    assert_notified(:copy_contract, recipient: @other, params: { comment: "Hi" })
  end

  test "fan-out stores the registered key in the job payload" do
    job = RecordingStudioNotifications.notify_fan_out(
      recipient_scope: :copy_contract_people,
      notification_type: :copy_contract,
      params: { name: "Ada", page: "Notes", comment: "Hi" },
      idempotency_key: "copy-fan-#{SecureRandom.hex(4)}"
    )

    payload = job.arguments.first
    assert_equal "dummy.notifications.types.page_comment.title", payload.fetch("title_key")
    assert_equal "dummy.notifications.types.page_comment.body", payload.fetch("body_key")
    assert_equal "Ada", payload.fetch("params").fetch("name")
  end

  test "passing a title key raises and creates nothing" do
    assert_no_difference -> { RecordingStudioNotifications::Notification.count } do
      error = assert_raises(ArgumentError) { notify_copy(title_key: "dummy.notifications.literal.title") }
      assert_includes error.message, "title_key: is registered on the notification type"
      assert_includes error.message, "v0.25"
    end
  end

  test "assert_notified fails when nothing was sent" do
    error = assert_raises(Minitest::Assertion) do
      assert_notified(:copy_contract, recipient: @recipient, params: { name: "Missing" })
    end

    assert_includes error.message, "copy_contract"
  end

  private

  def notify_copy(recipient: @recipient, **attributes)
    RecordingStudioNotifications.notify(
      notification_type: :copy_contract,
      recipient: recipient,
      params: { name: "Ada", page: "Notes", comment: "Hi" },
      deliver_later: false,
      idempotency_key: "copy-#{SecureRandom.hex(4)}",
      **attributes
    )
  end
end
