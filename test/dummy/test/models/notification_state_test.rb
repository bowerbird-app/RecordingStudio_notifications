# frozen_string_literal: true

require "test_helper"

class NotificationStateTest < ActiveSupport::TestCase
  setup do
    @recipient = User.create!(
      email: "notification-state-#{SecureRandom.uuid}@example.test",
      password: "Password123!",
      password_confirmation: "Password123!"
    )
    RecordingStudioNotifications.notification_types.register(
      :notification_state_global,
      title_key: "dummy.notifications.literal.title",
      body_key: "dummy.notifications.literal.sentence",
      trigger_key: "recording_studio.notifications.types.generic.trigger",
      params: %i[text],
      sample_params: { text: "Sample" },

      label_key: "dummy.notifications.types.notification_state_global.label",
      scope: :global,
      default_channels: [:in_app],
      available_channels: [:in_app]
    )
    RecordingStudioNotifications.notification_types.register(
      :notification_state_root,
      title_key: "dummy.notifications.literal.title",
      body_key: "dummy.notifications.literal.sentence",
      trigger_key: "recording_studio.notifications.types.generic.trigger",
      params: %i[text],
      sample_params: { text: "Sample" },

      label_key: "dummy.notifications.types.notification_state_root.label",
      scope: :root,
      default_channels: [:in_app],
      available_channels: [:in_app]
    )
    RecordingStudioNotifications.notification_types.register(
      :notification_state_optional,
      title_key: "dummy.notifications.literal.title",
      body_key: "dummy.notifications.literal.sentence",
      trigger_key: "recording_studio.notifications.types.generic.trigger",
      params: %i[text],
      sample_params: { text: "Sample" },

      label_key: "dummy.notifications.types.notification_state_optional.label",
      scope: :optional_root,
      default_channels: [:in_app],
      available_channels: [:in_app]
    )
  end

  test "read archive and scope helpers keep the first timestamp" do
    notification = RecordingStudioNotifications.notify(
      params: { text: "State helpers" },
      notification_type: :notification_state_global,
      recipient: @recipient,
      deliver_later: false,
      idempotency_key: "notification-state-#{SecureRandom.uuid}"
    )
    read_at = Time.utc(2026, 10, 17, 12, 0, 0)
    archived_at = Time.utc(2026, 10, 17, 13, 0, 0)

    assert notification.global?
    assert notification.rootless?
    refute notification.archived?

    notification.mark_read!(at: read_at)
    notification.mark_read!(at: read_at + 1.hour)
    assert_equal read_at, notification.reload.read_at

    notification.mark_unread!
    assert notification.reload.unread?
    assert_nil notification.read_at
    assert_nil notification.cleared_at

    notification.archive!(at: archived_at)
    notification.archive!(at: archived_at + 1.hour)
    assert notification.reload.archived?
    assert_equal archived_at, notification.archived_at

    notification.unarchive!
    refute notification.reload.archived?
  end

  test "root scope requires a root and global scope rejects one" do
    missing_root = RecordingStudioNotifications::Notification.new(
      title_key: "dummy.notifications.literal.title",
      params: { text: "Needs a root" },
      notification_type: "notification_state_root",
      recipient: @recipient,
    )
    refute missing_root.valid?
    assert_includes missing_root.errors[:root_recording], "is required"

    Current.actor = @recipient
    root = RecordingStudio.create_root_recording!(
      Workspace.create!(name: "State root #{SecureRandom.hex(4)}"),
      actor: @recipient
    )
    global_with_root = RecordingStudioNotifications::Notification.new(
      title_key: "dummy.notifications.literal.title",
      params: { text: "Global stays rootless" },
      notification_type: "notification_state_global",
      recipient: @recipient,
      root_recording: root
    )
    refute global_with_root.valid?
    assert_includes global_with_root.errors[:root_recording], "must be blank for global notifications"
  ensure
    Current.actor = nil
  end

  test "optional root rejects a recording from a different root" do
    Current.actor = @recipient
    first_root = RecordingStudio.create_root_recording!(
      Workspace.create!(name: "State A #{SecureRandom.hex(4)}"),
      actor: @recipient
    )
    second_root = RecordingStudio.create_root_recording!(
      Workspace.create!(name: "State B #{SecureRandom.hex(4)}"),
      actor: @recipient
    )
    mismatched = RecordingStudioNotifications::Notification.new(
      title_key: "dummy.notifications.literal.title",
      params: { text: "Mismatched roots" },
      notification_type: "notification_state_optional",
      recipient: @recipient,
      root_recording: first_root,
      recording: second_root
    )

    refute mismatched.valid?
    assert_includes mismatched.errors[:root_recording], "must match recording and notifiable root"
  ensure
    Current.actor = nil
  end
end
