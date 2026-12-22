# frozen_string_literal: true

require "test_helper"

class NotifyAdminTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  setup do
    @owner = User.create!(
      email: "notify-admin-owner-#{SecureRandom.uuid}@example.test",
      password: "Password123!",
      password_confirmation: "Password123!"
    )
    @staff = User.create!(
      email: "notify-admin-staff-#{SecureRandom.uuid}@example.test",
      password: "Password123!",
      password_confirmation: "Password123!"
    )
    @member = User.create!(
      email: "notify-admin-member-#{SecureRandom.uuid}@example.test",
      password: "Password123!",
      password_confirmation: "Password123!"
    )
    @admin_root = grant_admin_root_view!(@owner, role: :admin)
    grant_admin_root_view!(@staff)
    RecordingStudioNotifications.notification_types.register(
      :admin_root_notify_test,
      title_key: "dummy.notifications.literal.title",
      body_key: "dummy.notifications.literal.sentence",
      trigger_key: "recording_studio.notifications.types.generic.trigger",
      params: %i[text],
      sample_params: { text: "Sample" },
      label_key: "dummy.notifications.types.admin_root_notify_test.label",
      default_channels: [:in_app],
      available_channels: [:in_app],
      audience: :admin,
      scope: :root
    )
    RecordingStudioNotifications.notification_types.register(
      :admin_root_notify_user_test,
      title_key: "dummy.notifications.literal.title",
      body_key: "dummy.notifications.literal.sentence",
      trigger_key: "recording_studio.notifications.types.generic.trigger",
      params: %i[text],
      sample_params: { text: "Sample" },
      label_key: "dummy.notifications.types.admin_root_notify_user_test.label",
      default_channels: [:in_app],
      available_channels: [:in_app],
      scope: :optional_root
    )
  end

  test "notify_admin fans out to admin root actors with the admin root recording" do
    job = RecordingStudioNotifications.notify_admin(
      notification_type: :admin_root_notify_test,
      idempotency_key: "notify-admin-#{SecureRandom.uuid}",
      actor: @owner,
      params: { text: "Admin alert" }
    )

    assert_instance_of RecordingStudioNotifications::FanOutJob, job
    payload = job.arguments.first
    assert_equal "admin_root", payload.fetch("recipient_scope")
    assert_equal @admin_root.to_global_id.to_s, payload.fetch("root_recording_gid")

    clear_enqueued_jobs
    job.perform_now

    recipients = RecordingStudioNotifications::Notification.where(
      notification_type: "admin_root_notify_test"
    ).map(&:recipient)
    assert_includes recipients, @owner
    assert_includes recipients, @staff
    refute_includes recipients, @member
    notification = RecordingStudioNotifications::Notification.find_by!(
      recipient: @staff,
      notification_type: "admin_root_notify_test"
    )
    assert_equal @admin_root.id, notification.root_recording_id
  end

  test "notify_admin uses Accessible admin_root by default" do
    assert_equal RecordingStudioAccessible.admin_root, RecordingStudioNotifications.configuration.resolve_admin_root
    assert_equal @admin_root, RecordingStudioNotifications.configuration.resolve_admin_root
  end

  test "notify_admin noops when admin_root_resolver returns nil" do
    original = RecordingStudioNotifications.configuration.admin_root_resolver
    RecordingStudioNotifications.configuration.admin_root_resolver = -> {}

    assert_no_enqueued_jobs only: RecordingStudioNotifications::FanOutJob do
      result = RecordingStudioNotifications.notify_admin(
        notification_type: :admin_root_notify_test,
        idempotency_key: "notify-admin-blank-root",
        params: { text: "Admin alert" }
      )
      assert_nil result
    end
  ensure
    RecordingStudioNotifications.configuration.admin_root_resolver = original
  end

  test "notify_admin noops when admin_root_resolver is nil" do
    original = RecordingStudioNotifications.configuration.admin_root_resolver
    RecordingStudioNotifications.configuration.admin_root_resolver = nil

    assert_no_enqueued_jobs only: RecordingStudioNotifications::FanOutJob do
      result = RecordingStudioNotifications.notify_admin(
        notification_type: :admin_root_notify_test,
        idempotency_key: "notify-admin-missing-root",
        params: { text: "Admin alert" }
      )
      assert_nil result
    end
    assert_equal 0, RecordingStudioNotifications::Notification.where(
      notification_type: "admin_root_notify_test"
    ).count
  ensure
    RecordingStudioNotifications.configuration.admin_root_resolver = original
  end

  test "notify_admin raises for a user audience type" do
    error = assert_raises(ArgumentError) do
      RecordingStudioNotifications.notify_admin(
        notification_type: :admin_root_notify_user_test,
        idempotency_key: "notify-admin-user",
        params: { text: "Nope" }
      )
    end

    assert_equal "notification_type must be a registered admin type", error.message
  end
end
