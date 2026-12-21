# frozen_string_literal: true

require "test_helper"

class PreferenceCatalogTest < Minitest::Test
  def test_lists_visible_types_and_skips_root_types_without_a_root
    registry = RecordingStudioNotifications::NotificationTypeRegistry.new
    register(registry, :shown, scope: :optional_root)
    register(registry, :rooted, scope: :root)
    register(
      registry,
      :hidden,
      scope: :optional_root,
      visible_to: ->(recipient) { recipient == :staff }
    )

    RecordingStudioNotifications.stub(:notification_types, registry) do
      member = RecordingStudioNotifications::Services::PreferenceCatalog.new(recipient: :member, root_recording: nil)
      assert_equal %w[shown], member.allowed_type_keys
      assert member.find_type("shown")
      refute member.find_type("rooted")
      refute member.find_type("hidden")

      with_root = RecordingStudioNotifications::Services::PreferenceCatalog.new(recipient: :member, root_recording: Object.new)
      assert_equal %w[rooted shown], with_root.allowed_type_keys.sort

      staff = RecordingStudioNotifications::Services::PreferenceCatalog.new(recipient: :staff, root_recording: nil)
      assert_equal %w[hidden shown], staff.allowed_type_keys.sort

      register(
        registry,
        :user_email_only,
        scope: :optional_root,
        visible_to: ->(recipient) { recipient.email.end_with?("@staff.example.test") }
      )
      api_client = RecordingStudioNotifications::Services::PreferenceCatalog.new(
        recipient: Object.new,
        root_recording: nil
      )
      refute_includes api_client.allowed_type_keys, "user_email_only"
    end
  end

  def test_channel_and_cadence_lists_follow_the_type
    registry = RecordingStudioNotifications::NotificationTypeRegistry.new
    type = register(
      registry,
      :digest,
      available_channels: %i[in_app email],
      required_channels: [:in_app],
      default_channels: %i[in_app email],
      allowed_cadences: %i[individual weekly],
      default_cadence: :weekly
    )

    adapter = Object.new
    adapter.define_singleton_method(:deliver) { |**| }
    already_registered = RecordingStudioNotifications.channels.registered?(:email)
    RecordingStudioNotifications.channels.register(:email, adapter) unless already_registered

    RecordingStudioNotifications.stub(:notification_types, registry) do
      catalog = RecordingStudioNotifications::Services::PreferenceCatalog.new(recipient: :member, root_recording: nil)
      assert_equal %w[in_app email], catalog.allowed_channel_keys(type)
      assert_equal %w[email], catalog.allowed_optional_channel_keys(type)
      assert_equal %w[individual weekly], catalog.allowed_cadence_keys(type)
    end
  end

  def test_unregistered_optional_channels_are_hidden
    registry = RecordingStudioNotifications::NotificationTypeRegistry.new
    type = register(
      registry,
      :push_ready,
      available_channels: %i[in_app push],
      default_channels: %i[in_app push]
    )

    RecordingStudioNotifications.stub(:notification_types, registry) do
      catalog = RecordingStudioNotifications::Services::PreferenceCatalog.new(recipient: :member, root_recording: nil)
      assert_equal %w[in_app], catalog.allowed_channel_keys(type)
      assert_equal %w[in_app], catalog.allowed_optional_channel_keys(type)
    end
  end

  private

  def register(registry, key, **)
    registry.register(
      key,
      label_key: "recording_studio.notifications.types.generic.label",
      title_key: "recording_studio.notifications.types.generic.title",
      body_key: "recording_studio.notifications.types.generic.body",
      trigger_key: "recording_studio.notifications.types.generic.trigger",
      params: [:name],
      sample_params: { name: "Ada" },
      default_channels: [:in_app],
      available_channels: [:in_app],
      **
    )
  end
end
