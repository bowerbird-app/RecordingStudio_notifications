# frozen_string_literal: true

require "test_helper"

class ConfigurationTest < Minitest::Test
  def setup
    @configuration = RecordingStudioNotifications::Configuration.new
  end

  def test_defaults_register_generic_type_and_in_app_channel
    assert_equal [:in_app], @configuration.default_channels
    assert_equal [], @configuration.auto_default_channels
    assert_equal({}, @configuration.default_channel_overrides)
    assert_equal [], @configuration.to_h.fetch(:auto_default_channels)
    assert_equal({}, @configuration.to_h.fetch(:default_channel_overrides))
    assert @configuration.channels.registered?(:in_app)
    assert @configuration.notification_types.registered?(:generic)
    generic_type = @configuration.notification_types.fetch(:generic)
    assert_equal :bell, generic_type.icon
    assert_equal [:individual], generic_type.allowed_cadences
    assert_equal :individual, generic_type.default_cadence
    assert_nil generic_type.required_cadence
    assert_nil generic_type.visible_to
    assert generic_type.visible_to?(Object.new)
    assert_equal true, generic_type.inbox
    assert_equal({}, generic_type.channel_options)
    assert generic_type.channel_options.frozen?
    assert_equal "recording_studio.notifications.types.generic.title", generic_type.title_key
    assert_equal "recording_studio.notifications.types.generic.body", generic_type.body_key
    assert_equal "recording_studio.notifications.types.generic.trigger", generic_type.trigger_key
    assert_equal({ name: "Ada" }, generic_type.sample_params)
    assert_equal [:name], generic_type.params
    refute @configuration.to_h.key?(:strict_registration)
    assert_equal "Hi Ada, you have a new notification",
                 RecordingStudioNotifications::Translation.display(generic_type.title_key, generic_type.sample_params)
    assert_equal "Ada, there's something new for you.",
                 RecordingStudioNotifications::Translation.display(generic_type.body_key, generic_type.sample_params)
    assert_equal "current_root", @configuration.default_inbox_scope
    assert_equal "current_root", @configuration.to_h.fetch(:default_inbox_scope)
    assert_respond_to @configuration.admin_root_resolver, :call
    assert_nil @configuration.resolve_admin_root
    assert @configuration.recipient_scopes.registered?(:admin_root)
    assert_equal 1.year, @configuration.unsubscribe_expires_in
    assert_equal 1.year, @configuration.to_h.fetch(:unsubscribe_expires_in)
    assert_equal true, @configuration.deliver_later
    assert_equal 60, @configuration.polling_interval_seconds
    assert_equal [], @configuration.menu_poll_skipped_before_actions
    assert_equal [], @configuration.to_h.fetch(:menu_poll_skipped_before_actions)
    assert_equal 15.minutes, @configuration.rollup_reservation_timeout
    assert_equal false, @configuration.rollup_delivery_enabled
  end

  def test_menu_poll_skipped_before_actions_stores_unique_callback_names
    @configuration.menu_poll_skipped_before_actions = ["prepare_signed_in_page", :prepare_signed_in_page]

    assert_equal [:prepare_signed_in_page], @configuration.menu_poll_skipped_before_actions
    assert_equal [:prepare_signed_in_page], @configuration.to_h.fetch(:menu_poll_skipped_before_actions)
    assert @configuration.menu_poll_skipped_before_actions.frozen?
  end

  def test_merge_updates_known_attributes_and_ignores_unknown_keys
    @configuration.merge!(
      "allowed_url_hosts" => ["example.com"],
      queue_name: :notifications,
      polling_interval_seconds: 30,
      auto_default_channels: ["push"],
      default_channel_overrides: { "page_comment" => ["email"] },
      unknown: true
    )

    assert_equal ["example.com"], @configuration.allowed_url_hosts
    assert_equal :notifications, @configuration.queue_name
    assert_equal 30, @configuration.polling_interval_seconds
    assert_equal [:push], @configuration.auto_default_channels
    assert_equal({ page_comment: [:email] }, @configuration.default_channel_overrides)
    refute_respond_to @configuration, :strict_registration
    refute_respond_to @configuration, :unknown
  end

  def test_effective_default_channels_apply_overrides_and_auto_channels_at_resolution_time
    adapter = Object.new
    adapter.define_singleton_method(:deliver) { |**| }
    @configuration.channels.register(:email, adapter)
    @configuration.auto_default_channels = [:push]
    @configuration.default_channel_overrides = { later_type: [:email] }

    type = register_channel_type(
      :later_type,
      default_channels: [:in_app],
      available_channels: %i[in_app email]
    )
    assert_equal [:in_app], type.default_channels
    assert_equal [:email], @configuration.effective_default_channels_for(type)

    skipped = register_channel_type(
      :email_only,
      default_channels: [:email],
      available_channels: [:email]
    )
    assert_equal [:email], @configuration.effective_default_channels_for(skipped)
    assert_equal [:in_app], @configuration.effective_default_channels_for(
      register_channel_type(
        :push_unregistered,
        default_channels: [:in_app],
        available_channels: %i[in_app push]
      )
    )

    @configuration.channels.register(:push, adapter)
    with_push = register_channel_type(
      :push_ready,
      default_channels: [:in_app],
      available_channels: %i[in_app push]
    )
    assert_equal %i[in_app push], @configuration.effective_default_channels_for(with_push)
    assert_equal [:email], @configuration.effective_default_channels_for(type)
  end

  def test_effective_default_channels_keep_required_channels_and_drop_unregistered_optional_defaults
    type = register_channel_type(
      :required_in_app,
      default_channels: %i[in_app push],
      required_channels: [:in_app],
      available_channels: %i[in_app push]
    )

    assert_equal [:in_app], @configuration.effective_default_channels_for(type)
    assert_equal [:in_app], @configuration.registered_optional_channels_for(
      register_channel_type(
        :optional_push,
        default_channels: [:in_app],
        available_channels: %i[in_app push]
      )
    )
  end

  def test_default_channel_overrides_must_be_a_hash
    error = assert_raises(ArgumentError) { @configuration.default_channel_overrides = [:push] }
    assert_equal "default_channel_overrides must be a Hash", error.message
  end

  def test_inbox_defaults_true_and_rejects_a_required_in_app_channel
    hidden = @configuration.notification_types.register(
      :inbox_hidden,
      title_key: "dummy.notifications.literal.title",
      body_key: "dummy.notifications.literal.sentence",
      trigger_key: "recording_studio.notifications.types.generic.trigger",
      params: %i[text],
      sample_params: { text: "Sample" },

      label_key: "recording_studio.notifications.types.generic.label",
      inbox: false,
      default_channels: [:in_app],
      available_channels: [:in_app]
    )
    assert_equal false, hidden.inbox

    error = assert_raises(ArgumentError) do
      @configuration.notification_types.register(
        :inbox_required,
        title_key: "dummy.notifications.literal.title",
        body_key: "dummy.notifications.literal.sentence",
        trigger_key: "recording_studio.notifications.types.generic.trigger",
        params: %i[text],
        sample_params: { text: "Sample" },

        label_key: "recording_studio.notifications.types.generic.label",
        inbox: false,
        required_channels: [:in_app],
        available_channels: [:in_app]
      )
    end
    assert_equal "inbox cannot be false when in_app is a required channel", error.message
    refute @configuration.notification_types.registered?(:inbox_required)
  end

  def test_merge_sets_unsubscribe_expiry
    @configuration.merge!("unsubscribe_expires_in" => 2.days)

    assert_equal 2.days, @configuration.unsubscribe_expires_in
  end

  def test_notification_type_registry_requires_non_blank_keys
    assert_raises(ArgumentError) do
      @configuration.notification_types.register("", label_key: "recording_studio.notifications.types.generic.label")
    end
  end

  def test_channel_registry_requires_deliver_adapter
    assert_raises(ArgumentError) do
      @configuration.channels.register(:broken, Object.new)
    end
  end

  def test_merge_ignores_a_value_that_cannot_be_enumerated
    @configuration.queue_name = :keep

    @configuration.merge!(nil)

    assert_equal :keep, @configuration.queue_name
  end

  def test_resolve_actor_calls_the_resolver
    @configuration.actor_resolver = -> { :current_actor }

    assert_equal :current_actor, @configuration.resolve_actor

    @configuration.actor_resolver = nil

    assert_nil @configuration.resolve_actor
  end

  def test_resolve_current_root_uses_current_recording_and_ignores_a_missing_controller
    controller = Object.new
    controller.define_singleton_method(:current_recording) { :selected_root }

    assert_equal :selected_root, @configuration.resolve_current_root(controller: controller)
    assert_nil @configuration.resolve_current_root(controller: nil)
  end

  def test_layout_accepts_nil_false_a_name_and_a_keyword_callable
    assert_nil @configuration.layout

    @configuration.layout = false
    assert_equal false, @configuration.layout

    @configuration.layout = "admin"
    assert_equal "admin", @configuration.layout

    callable = ->(controller:) { controller.class.name }
    @configuration.layout = callable
    assert_equal callable, @configuration.layout

    assert_raises(ArgumentError) { @configuration.layout = "  " }
    assert_equal callable, @configuration.layout
    assert_raises(ArgumentError) { @configuration.layout = ->(controller) { "admin-#{controller.class}" } }
    assert_equal callable, @configuration.layout
    assert_raises(ArgumentError) { @configuration.layout = Object.new }
    assert_equal callable, @configuration.layout
  end

  def test_controllers_do_not_hardcode_a_recording_studio_layout
    root = File.expand_path("..", __dir__)

    assert_empty RecordingStudio::Layout.hardcoded_layout_paths(root)
  end

  def test_to_h_reports_runtime_registries
    result = @configuration.to_h

    assert_includes result.fetch(:notification_types), :generic
    assert_includes result.fetch(:channels), :in_app
    refute result.key?(:hooks_registered)
  end

  private

  def register_channel_type(key, **)
    @configuration.notification_types.register(
      key,
      label_key: "recording_studio.notifications.types.generic.label",
      title_key: "recording_studio.notifications.types.generic.title",
      body_key: "recording_studio.notifications.types.generic.body",
      trigger_key: "recording_studio.notifications.types.generic.trigger",
      params: [:name],
      sample_params: { name: "Ada" },
      **
    )
  end
end
