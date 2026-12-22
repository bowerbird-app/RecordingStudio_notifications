# frozen_string_literal: true

require "test_helper"

class AdminRootNotificationsTest < Minitest::Test
  FakeActor = Struct.new(:id)

  def setup
    @original_configuration = RecordingStudioNotifications.instance_variable_get(:@configuration)
    RecordingStudioNotifications.reset_configuration!
    @admin_root = Object.new
    @staff = FakeActor.new("staff")
    @member = FakeActor.new("member")
  end

  def teardown
    restore_accessible!
    RecordingStudioNotifications.instance_variable_set(:@configuration, @original_configuration)
  end

  def test_admin_root_resolver_defaults_to_accessible_admin_root
    configuration = RecordingStudioNotifications.configuration

    assert_respond_to configuration.admin_root_resolver, :call
    assert_nil configuration.resolve_admin_root

    install_accessible!(allowed: [@staff])
    assert_nil configuration.resolve_admin_root

    admin_root = @admin_root
    RecordingStudioAccessible.define_singleton_method(:admin_root) { admin_root }
    assert_equal @admin_root, configuration.resolve_admin_root

    configuration.admin_root_resolver = nil
    assert_nil configuration.resolve_admin_root

    configuration.admin_root_resolver = -> {}
    assert_nil configuration.resolve_admin_root

    configuration.admin_root_resolver = -> { @admin_root }
    assert_equal @admin_root, configuration.resolve_admin_root
  end

  def test_default_configuration_registers_the_admin_root_recipient_scope
    assert RecordingStudioNotifications.configuration.recipient_scopes.registered?(:admin_root)
  end

  def test_user_types_keep_visible_to_behavior
    type = register_type(:member_alert)
    hidden = register_type(:staff_only, visible_to: ->(recipient) { recipient.id == "staff" })

    assert type.visible_to?(@member)
    assert hidden.visible_to?(@staff)
    refute hidden.visible_to?(@member)
  end

  def test_admin_types_fail_closed_without_admin_root_or_accessible
    type = register_type(:staff_alert, audience: :admin)

    refute type.visible_to?(@staff)

    RecordingStudioNotifications.configuration.admin_root_resolver = -> { @admin_root }
    refute type.visible_to?(@staff)
  end

  def test_admin_types_require_accessible_view_on_admin_root
    type = register_type(:staff_alert, audience: :admin)
    RecordingStudioNotifications.configuration.admin_root_resolver = -> { @admin_root }
    install_accessible!(allowed: [@staff])

    assert type.visible_to?(@staff)
    refute type.visible_to?(@member)
  end

  def test_admin_types_require_both_accessible_view_and_visible_to
    type = register_type(
      :staff_alert,
      audience: :admin,
      visible_to: ->(recipient) { recipient.id == "staff" }
    )
    RecordingStudioNotifications.configuration.admin_root_resolver = -> { @admin_root }
    other_staff = FakeActor.new("other")
    install_accessible!(allowed: [@staff, other_staff])

    assert type.visible_to?(@staff)
    refute type.visible_to?(other_staff)
    refute type.visible_to?(@member)
  end

  def test_preference_catalog_hides_admin_types_unless_admin_root_view_passes
    register_type(:member_alert)
    register_type(:staff_alert, audience: :admin)
    RecordingStudioNotifications.configuration.admin_root_resolver = -> { @admin_root }
    install_accessible!(allowed: [@staff])

    member = RecordingStudioNotifications::Services::PreferenceCatalog.new(recipient: @member)
    staff = RecordingStudioNotifications::Services::PreferenceCatalog.new(recipient: @staff)

    assert_equal %w[generic member_alert], member.allowed_type_keys.sort
    assert_equal %w[generic member_alert staff_alert], staff.allowed_type_keys.sort
  end

  def test_admin_root_scope_lists_accessible_view_actors
    RecordingStudioNotifications.configuration.admin_root_resolver = -> { @admin_root }
    install_accessible!(allowed: [@staff], actors: [@staff])
    context = RecordingStudioNotifications::RecipientScopeRegistry::Context.new

    recipients = RecordingStudioNotifications.configuration.recipient_scopes.resolve(:admin_root, context)

    assert_equal [@staff], recipients
  end

  def test_notify_admin_raises_for_missing_or_user_types
    register_type(:member_alert)

    missing = assert_raises(ArgumentError) do
      RecordingStudioNotifications.notify_admin(notification_type: :missing, idempotency_key: "missing")
    end
    user = assert_raises(ArgumentError) do
      RecordingStudioNotifications.notify_admin(notification_type: :member_alert, idempotency_key: "user")
    end

    assert_equal "notification_type must be a registered admin type", missing.message
    assert_equal "notification_type must be a registered admin type", user.message
  end

  def test_notify_admin_uses_the_default_accessible_admin_root
    register_type(:staff_alert, audience: :admin, scope: :root)
    install_accessible!(allowed: [@staff])
    admin_root = @admin_root
    RecordingStudioAccessible.define_singleton_method(:admin_root) { admin_root }
    captured = nil
    RecordingStudioNotifications.stub(:notify_fan_out, ->(**kwargs) { captured = kwargs }) do
      RecordingStudioNotifications.notify_admin(
        notification_type: :staff_alert,
        idempotency_key: "admin-default-root",
        params: { name: "Ada" }
      )
    end

    assert_equal @admin_root, captured.fetch(:root_recording)
  end

  def test_notify_admin_noops_when_admin_root_is_nil
    register_type(:staff_alert, audience: :admin)
    RecordingStudioNotifications.configuration.admin_root_resolver = nil
    called = false
    RecordingStudioNotifications.stub(:notify_fan_out, ->(**) { called = true }) do
      result = RecordingStudioNotifications.notify_admin(
        notification_type: :staff_alert,
        idempotency_key: "admin-noop",
        params: { name: "Ada" }
      )

      assert_nil result
    end
    refute called
  end

  def test_notify_admin_fans_out_to_admin_root
    register_type(:staff_alert, audience: :admin, scope: :root)
    RecordingStudioNotifications.configuration.admin_root_resolver = -> { @admin_root }
    captured = nil
    RecordingStudioNotifications.stub(:notify_fan_out, ->(**kwargs) { captured = kwargs }) do
      RecordingStudioNotifications.notify_admin(
        notification_type: :staff_alert,
        idempotency_key: "admin-fan-out",
        params: { name: "Ada" }
      )
    end

    assert_equal :admin_root, captured.fetch(:recipient_scope)
    assert_equal :staff_alert, captured.fetch(:notification_type)
    assert_equal "admin-fan-out", captured.fetch(:idempotency_key)
    assert_equal @admin_root, captured.fetch(:root_recording)
    assert_equal({ name: "Ada" }, captured.fetch(:params))
  end

  private

  def register_type(key, **)
    RecordingStudioNotifications.notification_types.register(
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

  def install_accessible!(allowed:, actors: allowed)
    restore_accessible!
    Object.const_set(:RecordingStudioAccessible, Module.new)
    RecordingStudioAccessible.define_singleton_method(:authorized?) do |actor:, recording:, role:|
      role.to_sym == :view && allowed.include?(actor) && !recording.nil?
    end
    RecordingStudioAccessible.define_singleton_method(:actors_with_access) do |recording:, minimum_role:|
      next [] if recording.nil? || minimum_role.to_sym != :view

      actors.map { |actor| Struct.new(:actor).new(actor) }
    end
  end

  def restore_accessible!
    Object.send(:remove_const, :RecordingStudioAccessible) if defined?(RecordingStudioAccessible)
  end
end
