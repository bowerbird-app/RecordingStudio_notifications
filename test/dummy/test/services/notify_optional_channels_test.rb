# frozen_string_literal: true

require "test_helper"

class NotifyOptionalChannelsTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  setup do
    @recipient = User.create!(
      email: "optional-channels-#{SecureRandom.uuid}@example.test",
      password: "Password123!",
      password_confirmation: "Password123!"
    )
    @original_auto = RecordingStudioNotifications.configuration.auto_default_channels
    @original_overrides = RecordingStudioNotifications.configuration.default_channel_overrides
    RecordingStudioNotifications.register_recipient_scope(:optional_channel_users) { [ @recipient ] }
  end

  teardown do
    RecordingStudioNotifications.configuration.auto_default_channels = @original_auto
    RecordingStudioNotifications.configuration.default_channel_overrides = @original_overrides
  end

  test "notify ignores an unregistered optional default channel" do
    register_type(
      :optional_push_default,
      default_channels: %i[in_app ghost_push],
      available_channels: %i[in_app ghost_push]
    )

    notification = RecordingStudioNotifications.notify(
      params: { text: "Skip missing push" },
      notification_type: :optional_push_default,
      recipient: @recipient,
      deliver_later: false
    )

    assert_equal [ "in_app" ], notification.deliveries.map(&:channel)
  end

  test "notify no-ops when every default channel is unregistered" do
    register_type(
      :optional_push_only,
      default_channels: [ :ghost_push ],
      available_channels: [ :ghost_push ]
    )

    assert_no_difference -> { RecordingStudioNotifications::Notification.where(recipient: @recipient).count } do
      result = RecordingStudioNotifications.notify(
        params: { text: "No registered defaults" },
        notification_type: :optional_push_only,
        recipient: @recipient,
        deliver_later: false
      )

      assert_nil result
    end
  end

  test "notify raises when a required channel is unregistered" do
    register_type(
      :required_push,
      default_channels: [],
      required_channels: [ :ghost_push ],
      available_channels: [ :ghost_push ]
    )

    error = assert_raises(ArgumentError) do
      RecordingStudioNotifications.notify(
        params: { text: "Required push missing" },
        notification_type: :required_push,
        recipient: @recipient,
        deliver_later: false
      )
    end

    assert_equal "channel is not registered: ghost_push", error.message
  end

  test "notify raises when the caller passes an unregistered channel" do
    register_type(
      :explicit_push,
      default_channels: [ :in_app ],
      available_channels: %i[in_app ghost_push]
    )

    error = assert_raises(ArgumentError) do
      RecordingStudioNotifications.notify(
        params: { text: "Caller asked for push" },
        notification_type: :explicit_push,
        recipient: @recipient,
        channels: [ :ghost_push ],
        deliver_later: false
      )
    end

    assert_equal "channel is not registered: ghost_push", error.message
  end

  test "notify_fan_out ignores an unregistered optional default channel" do
    register_type(
      :fan_optional_push,
      default_channels: %i[in_app ghost_push],
      available_channels: %i[in_app ghost_push]
    )

    run_fan_out(notification_type: :fan_optional_push, idempotency_key: "fan-optional-push")

    notification = RecordingStudioNotifications::Notification.find_by!(idempotency_key: "fan-optional-push")
    assert_equal [ "in_app" ], notification.deliveries.map(&:channel)
  end

  test "notify_fan_out no-ops when every default channel is unregistered" do
    register_type(
      :fan_push_only,
      default_channels: [ :ghost_push ],
      available_channels: [ :ghost_push ]
    )

    assert_no_difference -> { RecordingStudioNotifications::Notification.count } do
      run_fan_out(notification_type: :fan_push_only, idempotency_key: "fan-push-only")
    end
  end

  test "notify_fan_out raises when a required channel is unregistered" do
    register_type(
      :fan_required_push,
      default_channels: [],
      required_channels: [ :ghost_push ],
      available_channels: [ :ghost_push ]
    )

    error = assert_raises(ArgumentError) do
      run_fan_out(notification_type: :fan_required_push, idempotency_key: "fan-required-push")
    end

    assert_equal "channel is not registered: ghost_push", error.message
  end

  test "notify_fan_out raises when the caller passes an unregistered channel" do
    register_type(
      :fan_explicit_push,
      default_channels: [ :in_app ],
      available_channels: %i[in_app ghost_push]
    )

    error = assert_raises(ArgumentError) do
      run_fan_out(
        notification_type: :fan_explicit_push,
        idempotency_key: "fan-explicit-push",
        channels: [ :ghost_push ]
      )
    end

    assert_equal "channel is not registered: ghost_push", error.message
  end

  test "auto_default_channels enables a registered channel for types that list it" do
    register_push_adapter
    RecordingStudioNotifications.configuration.auto_default_channels = [ :push ]
    register_type(
      :auto_push_ready,
      default_channels: [ :in_app ],
      available_channels: %i[in_app push]
    )
    register_type(
      :auto_push_skipped,
      default_channels: [ :in_app ],
      available_channels: [ :in_app ]
    )

    ready = RecordingStudioNotifications.notify(
      params: { text: "Auto push" },
      notification_type: :auto_push_ready,
      recipient: @recipient,
      deliver_later: false
    )
    skipped = RecordingStudioNotifications.notify(
      params: { text: "No push available" },
      notification_type: :auto_push_skipped,
      recipient: @recipient,
      deliver_later: false
    )

    assert_equal %w[in_app push], ready.deliveries.map(&:channel).sort
    assert_equal [ "in_app" ], skipped.deliveries.map(&:channel)
  end

  test "auto_default_channels skips a channel that is not registered" do
    RecordingStudioNotifications.configuration.auto_default_channels = [ :ghost_push ]
    register_type(
      :auto_push_unregistered,
      default_channels: [ :in_app ],
      available_channels: %i[in_app ghost_push]
    )

    notification = RecordingStudioNotifications.notify(
      params: { text: "Push still missing" },
      notification_type: :auto_push_unregistered,
      recipient: @recipient,
      deliver_later: false
    )

    assert_equal [ "in_app" ], notification.deliveries.map(&:channel)
  end

  test "auto_default_channels still respects a saved preference" do
    register_push_adapter
    RecordingStudioNotifications.configuration.auto_default_channels = [ :push ]
    register_type(
      :auto_push_saved,
      default_channels: [ :in_app ],
      available_channels: %i[in_app push]
    )
    RecordingStudioNotifications::Preference.set!(
      recipient: @recipient,
      notification_type: :auto_push_saved,
      channel: :push,
      enabled: false
    )

    notification = RecordingStudioNotifications.notify(
      params: { text: "Push saved off" },
      notification_type: :auto_push_saved,
      recipient: @recipient,
      deliver_later: false
    )

    assert_equal [ "in_app" ], notification.deliveries.map(&:channel)
  end

  test "default_channel_overrides replace a type default after the type is registered" do
    register_override_adapter
    RecordingStudioNotifications.configuration.default_channel_overrides = {
      override_after_register: [ :override_mail ]
    }
    register_type(
      :override_after_register,
      default_channels: [ :in_app ],
      available_channels: %i[in_app override_mail]
    )

    notification = RecordingStudioNotifications.notify(
      params: { text: "Override to mail" },
      notification_type: :override_after_register,
      recipient: @recipient,
      deliver_later: false
    )

    assert_equal [ "override_mail" ], notification.deliveries.map(&:channel)
  end

  test "default_channel_overrides keep required channels and saved preferences" do
    register_override_adapter
    RecordingStudioNotifications.configuration.default_channel_overrides = {
      override_required: [ :override_mail ]
    }
    register_type(
      :override_required,
      default_channels: [ :in_app ],
      required_channels: [ :in_app ],
      available_channels: %i[in_app override_mail]
    )
    RecordingStudioNotifications::Preference.set!(
      recipient: @recipient,
      notification_type: :override_required,
      channel: :override_mail,
      enabled: false
    )

    notification = RecordingStudioNotifications.notify(
      params: { text: "Required stays" },
      notification_type: :override_required,
      recipient: @recipient,
      deliver_later: false
    )

    assert_equal [ "in_app" ], notification.deliveries.map(&:channel)
  end

  private

  def register_type(key, default_channels:, available_channels:, required_channels: [])
    RecordingStudioNotifications.notification_types.register(
      key,
      title_key: "dummy.notifications.literal.title",
      body_key: "dummy.notifications.literal.sentence",
      trigger_key: "recording_studio.notifications.types.generic.trigger",
      params: %i[text],
      sample_params: { text: "Sample" },
      label_key: "recording_studio.notifications.types.generic.label",
      scope: :global,
      default_channels: default_channels,
      required_channels: required_channels,
      available_channels: available_channels
    )
  end

  def register_push_adapter
    register_adapter(:push)
  end

  def register_override_adapter
    register_adapter(:override_mail)
  end

  def register_adapter(channel)
    return if RecordingStudioNotifications.channels.registered?(channel)

    adapter = Object.new
    adapter.define_singleton_method(:deliver) { |notification:, delivery:| delivery.mark_delivered! }
    RecordingStudioNotifications.channels.register(channel, adapter)
  end

  def run_fan_out(notification_type:, idempotency_key:, channels: nil)
    attributes = {
      params: { text: "Fan optional" },
      recipient_scope: :optional_channel_users,
      notification_type: notification_type,
      idempotency_key: idempotency_key
    }
    attributes[:channels] = channels unless channels.nil?
    job = RecordingStudioNotifications.notify_fan_out(**attributes)
    clear_enqueued_jobs
    RecordingStudioNotifications::Services::FanOut.perform(job.arguments.first)
  end
end
