# frozen_string_literal: true

require "test_helper"

class NotificationAcceptanceTest < Minitest::Test
  FakeActor = Struct.new(:id)
  FakeNotification = Struct.new(:recipient, :root_recording, :recording)

  def setup
    @original_configuration = RecordingStudioNotifications.instance_variable_get(:@configuration)
    RecordingStudioNotifications.reset_configuration!
  end

  def teardown
    Object.send(:remove_const, :RecordingStudioAccessible) if defined?(RecordingStudioAccessible)
    RecordingStudioNotifications.instance_variable_set(:@configuration, @original_configuration)
  end

  def test_notification_types_support_channels_scope_and_creation_action
    type = RecordingStudioNotifications.notification_types.register(
      :comment,
      title_key: "dummy.notifications.literal.title",
      body_key: "dummy.notifications.literal.sentence",
      trigger_key: "recording_studio.notifications.types.generic.trigger",
      params: %i[text],
      sample_params: { text: "Sample" },

      label_key: "recording_studio.notifications.types.generic.label",
      category: :page,
      icon: :chat_bubble_left_ellipsis,
      default_channels: [:in_app],
      required_channels: [:audit],
      available_channels: %i[in_app email audit],
      allowed_cadences: %i[individual daily weekly],
      default_cadence: :weekly,
      required_cadence: :daily,
      scope: :root,
      creation_action: :create_comment_notification
    )

    assert_equal [:in_app], type.default_channels
    assert_equal [:audit], type.required_channels
    assert_equal %i[in_app email audit], type.available_channels
    assert_equal %i[in_app email], type.optional_channels
    assert_equal :page, type.category
    assert_equal :chat_bubble_left_ellipsis, type.icon
    assert_equal %i[individual daily weekly], type.allowed_cadences
    assert_equal :weekly, type.default_cadence
    assert_equal :daily, type.required_cadence
    assert_equal :root, type.scope
    assert_equal :create_comment_notification, type.creation_action
    assert_nil type.visible_to
    assert type.visible_to?(FakeActor.new("1"))
  end

  def test_notification_types_accept_optional_visible_to
    staff_only = ->(recipient) { recipient.id == "staff" }
    type = RecordingStudioNotifications.notification_types.register(
      :staff_terms,
      title_key: "dummy.notifications.literal.title",
      body_key: "dummy.notifications.literal.sentence",
      trigger_key: "recording_studio.notifications.types.generic.trigger",
      params: %i[text],
      sample_params: { text: "Sample" },

      label_key: "recording_studio.notifications.types.generic.label",
      visible_to: staff_only
    )

    assert_equal staff_only, type.visible_to
    assert type.visible_to?(FakeActor.new("staff"))
    refute type.visible_to?(FakeActor.new("member"))
  end

  def test_register_rejects_unknown_options
    assert_raises(ArgumentError) do
      RecordingStudioNotifications.notification_types.register(
        :unknown_option,
        title_key: "dummy.notifications.literal.title",
        body_key: "dummy.notifications.literal.sentence",
        trigger_key: "recording_studio.notifications.types.generic.trigger",
        params: %i[text],
        sample_params: { text: "Sample" },

        label_key: "recording_studio.notifications.types.generic.label",
        audience: :staff
      )
    end
  end

  def test_visible_to_must_be_callable
    assert_raises(ArgumentError) do
      RecordingStudioNotifications.notification_types.register(
        :bad_visible_to,
        title_key: "dummy.notifications.literal.title",
        body_key: "dummy.notifications.literal.sentence",
        trigger_key: "recording_studio.notifications.types.generic.trigger",
        params: %i[text],
        sample_params: { text: "Sample" },

        label_key: "recording_studio.notifications.types.generic.label",
        visible_to: :staff
      )
    end
  end

  def test_notification_type_scope_is_validated
    assert_raises(ArgumentError) do
      RecordingStudioNotifications.notification_types.register(:bad, label_key: "recording_studio.notifications.types.generic.label", scope: :workspace)
    end
  end

  def test_explicit_empty_default_channels_are_preserved
    type = RecordingStudioNotifications.notification_types.register(
      :audit_only,
      title_key: "dummy.notifications.literal.title",
      body_key: "dummy.notifications.literal.sentence",
      trigger_key: "recording_studio.notifications.types.generic.trigger",
      params: %i[text],
      sample_params: { text: "Sample" },

      label_key: "recording_studio.notifications.types.generic.label",
      default_channels: [],
      required_channels: [:audit],
      available_channels: [:audit]
    )

    assert_equal [], type.default_channels
    assert_equal [:audit], type.required_channels
    assert_equal [], type.optional_channels
  end

  def test_omitted_available_channels_allow_global_default_fallback
    type = RecordingStudioNotifications.notification_types.register(
      :fallback,
      label_key: "recording_studio.notifications.types.generic.label",
      title_key: "recording_studio.notifications.types.generic.title",
      body_key: "recording_studio.notifications.types.generic.body",
      trigger_key: "recording_studio.notifications.types.generic.trigger",
      params: %i[name],
      sample_params: { name: "Ada" }
    )

    assert_nil type.default_channels
    assert_nil type.available_channels
  end

  def test_omitted_icon_defaults_to_bell
    type = RecordingStudioNotifications.notification_types.register(
      :fallback_icon,
      label_key: "recording_studio.notifications.types.generic.label",
      title_key: "recording_studio.notifications.types.generic.title",
      body_key: "recording_studio.notifications.types.generic.body",
      trigger_key: "recording_studio.notifications.types.generic.trigger",
      params: %i[name],
      sample_params: { name: "Ada" }
    )

    assert_equal :bell, type.icon
  end

  def test_notification_type_cadence_configuration_is_validated
    registry = RecordingStudioNotifications.notification_types

    assert_raises(ArgumentError) do
      registry.register(:no_cadences, label_key: "recording_studio.notifications.types.generic.label", allowed_cadences: [])
    end

    assert_raises(ArgumentError) do
      registry.register(
        :invalid_default,
        title_key: "dummy.notifications.literal.title",
        body_key: "dummy.notifications.literal.sentence",
        trigger_key: "recording_studio.notifications.types.generic.trigger",
        params: %i[text],
        sample_params: { text: "Sample" },

        label_key: "recording_studio.notifications.types.generic.label",
        allowed_cadences: [:daily],
        default_cadence: :weekly
      )
    end

    assert_raises(ArgumentError) do
      registry.register(
        :invalid_required,
        title_key: "dummy.notifications.literal.title",
        body_key: "dummy.notifications.literal.sentence",
        trigger_key: "recording_studio.notifications.types.generic.trigger",
        params: %i[text],
        sample_params: { text: "Sample" },

        label_key: "recording_studio.notifications.types.generic.label",
        allowed_cadences: [:daily],
        default_cadence: :daily,
        required_cadence: :weekly
      )
    end

    assert_raises(ArgumentError) do
      registry.register(:unknown_cadence, label_key: "recording_studio.notifications.types.generic.label", allowed_cadences: [:hourly])
    end
  end

  def test_preferences_model_limits_settings_to_optional_channels
    source = File.read(File.expand_path("../app/models/recording_studio_notifications/preference.rb", __dir__))

    assert_includes source, "optional_channels"
    assert_includes source, "enabled_for?"
    assert_includes source, "set!"
  end

  def test_notify_applies_required_channels_preferences_creation_auth_and_instrumentation
    source = %w[notify.rb inbox_flag.rb].map do |name|
      File.read(File.expand_path("../lib/recording_studio_notifications/services/#{name}", __dir__))
    end.join

    assert_includes source, "type_definition.required_channels"
    assert_includes source, "Preference.enabled_for?"
    assert_includes source, "creation_action"
    assert_includes source, "notify.recording_studio_notifications"
    assert_includes source, "RootResolver.consistent?"
    assert_includes source, "default: requested.include?(channel)"
    assert_includes source, "enqueue_or_deliver!(notification) if should_deliver"
    assert_includes source, "create_deliveries!(notification)"
    assert_includes source, "return nil if channel_keys.empty?"
    refute_includes source, "at least one channel is required"
  end

  def test_delivery_uses_channel_architecture_and_instrumentation
    job = File.read(File.expand_path("../app/jobs/recording_studio_notifications/delivery_job.rb", __dir__))
    adapter = File.read(File.expand_path("../lib/recording_studio_notifications/channel_registry.rb", __dir__))

    assert_includes adapter, "class InAppAdapter"
    assert_includes job, "RecordingStudioNotifications.channels.fetch"
    assert_includes job, "delivery.mark_delivered! if current.pending? || current.processing?"
    assert_includes job, "deliver.recording_studio_notifications"
  end

  def test_authorization_uses_accessible_for_root_visibility_and_preferences
    calls = []
    fake_accessible = Module.new do
      define_singleton_method(:authorized_action?) do |**kwargs|
        calls << kwargs
        kwargs[:action] == :view
      end
    end
    Object.const_set(:RecordingStudioAccessible, fake_accessible)

    actor = FakeActor.new("1")
    notification = FakeNotification.new(actor, Object.new, nil)

    assert RecordingStudioNotifications::Services::NotificationAuthorization.visible_notification?(
      actor: actor,
      notification: notification
    )
    assert_equal :view, calls.last.fetch(:action)

    refute RecordingStudioNotifications::Services::NotificationAuthorization.preferences_allowed?(
      actor: actor,
      recipient: actor
    )
    assert_equal :"recording_studio_notifications.manage_preferences", calls.last.fetch(:action)
  end

  def test_reply_visibility_allows_a_recording_grant_when_the_root_is_hidden
    actor = FakeActor.new("1")
    root = Object.new
    recording = Object.new
    notification = FakeNotification.new(actor, root, recording)
    asked = install_view_check { |target| target.equal?(recording) }

    assert reply_visible?(actor, notification)
    assert_includes asked, recording

    asked.clear
    refute notification_visible?(actor, notification)
    assert_equal [root], asked
  end

  def test_reply_visibility_falls_back_to_the_root_when_the_recording_is_hidden
    actor = FakeActor.new("1")
    root = Object.new
    recording = Object.new
    notification = FakeNotification.new(actor, root, recording)
    asked = install_view_check { |target| target.equal?(root) }

    assert reply_visible?(actor, notification)
    assert_includes asked, recording
    assert_includes asked, root
  end

  def test_reply_visibility_rejects_when_neither_recording_nor_root_is_visible
    actor = FakeActor.new("1")
    notification = FakeNotification.new(actor, Object.new, Object.new)
    install_view_check { false }

    refute reply_visible?(actor, notification)
    refute notification_visible?(actor, notification)
  end

  def test_reply_visibility_rejects_a_different_actor_who_can_view_the_recording
    recipient = FakeActor.new("1")
    stranger = FakeActor.new("2")
    recording = Object.new
    notification = FakeNotification.new(recipient, Object.new, recording)
    install_view_check { |target| target.equal?(recording) }

    refute reply_visible?(stranger, notification)
  end

  def test_reply_visibility_without_accessible_matches_root_visibility
    Object.send(:remove_const, :RecordingStudioAccessible) if defined?(RecordingStudioAccessible)
    actor = FakeActor.new("1")
    notification = FakeNotification.new(actor, Object.new, Object.new)

    assert notification_visible?(actor, notification)
    assert_equal notification_visible?(actor, notification), reply_visible?(actor, notification)
  end

  def test_inbox_is_current_root_only_with_rootless_notifications
    controller = File.read(File.expand_path(
                             "../app/controllers/recording_studio_notifications/notifications_controller.rb", __dir__
                           ))
    routes = File.read(File.expand_path("../config/routes.rb", __dir__))
    application_controller = File.read(File.expand_path(
                                         "../app/controllers/recording_studio_notifications/application_controller.rb", __dir__
                                       ))
    model = File.read(File.expand_path("../app/models/recording_studio_notifications/notification.rb", __dir__))
    index_view = File.read(File.expand_path("../app/views/recording_studio_notifications/notifications/index.html.erb",
                                            __dir__))
    clear_all_stream = File.read(File.expand_path(
                                   "../app/views/recording_studio_notifications/notifications/clear_all.turbo_stream.erb",
                                   __dir__
                                 ))
    page_view = File.read(File.expand_path("../app/views/recording_studio_notifications/notifications/_page.html.erb",
                                           __dir__))
    group_partial = File.read(File.expand_path("../app/views/recording_studio_notifications/notifications/_group.html.erb",
                                               __dir__))
    notification_partial = File.read(File.expand_path(
                                       "../app/views/recording_studio_notifications/notifications/_notification.html.erb", __dir__
                                     ))
    notifications_helper = File.read(File.expand_path(
                                       "../app/helpers/recording_studio_notifications/notifications_helper.rb", __dir__
                                     ))
    initializer = File.read(File.expand_path("../test/dummy/config/initializers/recording_studio_notifications.rb",
                                             __dir__))
    accessible_initializer = File.read(File.expand_path(
                                         "../test/dummy/config/initializers/recording_studio_accessible.rb", __dir__
                                       ))

    assert_includes controller, 'require "recording_studio_notifications/services/inbox_grouping"'
    assert_includes controller, "def menu"
    assert_includes controller, "def group_page"
    assert_includes controller, "def clear_all"
    assert_includes controller, "GROUP_NOTIFICATIONS_PER_PAGE = 20"
    assert_includes controller, "visible_notification_group(params[:group_id])"
    assert_includes controller, "@inbox_scope = notifications_inbox_scope"
    refute_includes controller, "@inbox_scope = \"all\""
    assert_includes controller, "polling_interval_seconds"
    assert_includes routes, "get :menu"
    assert_includes routes, 'get "groups/:group_id/page", action: :group_page'
    assert_includes routes, "patch :clear_all"
    refute_includes routes, "mark_group_read"
    assert_includes controller, "def recording_studio_root_switchable_scope_key"
    assert_includes model, "for_current_root_inbox"
    assert_includes model, "rootless_or_global"
    assert_includes model, "where(read_at: nil, cleared_at: nil)"
    assert_includes model, "def clear!"
    assert_includes application_controller, "RecordingStudio::RootSwitchable::ControllerSupport"
    assert_includes application_controller, "include RecordingStudio::ControllerLayout"
    assert_includes application_controller, "actor || RecordingStudioNotifications.configuration.resolve_actor"
    assert_includes controller, "UrlSafety.safe?(destination)"
    assert_includes index_view, "id=\"notifications-list\" class=\"flex flex-col\""
    assert_includes index_view, "flat_pack_page_nav("
    assert_includes index_view, "flat_pack_page_nav(round: true, style: :default)"
    assert_includes index_view, "notifications_page_heading :title"
    refute_includes index_view, "FlatPack::PageNav::Component.new("
    refute_includes index_view, "FlatPack::PageTitle::Component"
    refute_includes index_view, "anchor_href:"
    refute_includes index_view, "anchor_tooltip:"
    refute_includes index_view, "anchor_url:"
    assert_includes index_view, "FlatPack::Grid::Component.new(cols: 3, align: :start, class: \"rsn-inbox-grid\")"
    assert_includes index_view, "class: \"rsn-inbox-card lg:col-span-2\""
    assert_includes index_view, "grid-column: span 2"
    assert_includes index_view, "padding: 1.5rem"
    assert_includes index_view, "FlatPack::Card::Component.new(border: :strong,"
    refute_includes index_view, "Card::Component.new(style:"
    refute_includes index_view, "style: :outlined"
    assert_includes index_view, "card.body do"
    refute_includes index_view, "padding: :none"
    refute_includes index_view, "max-w-5xl"
    refute_includes index_view, "max-w-3xl"
    refute_includes index_view, "notifications/notifications/title"
    refute_includes index_view, "recording_studio_page_nav_right"
    assert_includes index_view, "register_page_nav notifications_t(\"inbox.clear_all\"), clear_all_notifications_path"
    assert_includes index_view, "register_page_nav notifications_t(\"inbox.settings\"), settings_path"
    refute_includes index_view, "url: clear_all_notifications_path"
    refute_includes index_view, "url: settings_path"
    assert_includes index_view, "turbo_stream: true"
    assert_includes clear_all_stream, "turbo_stream.remove_all"
    assert_includes clear_all_stream, "clear_all_notifications_path"
    refute_includes clear_all_stream, "notifications-title"
    refute_includes clear_all_stream, "notifications/title"
    refute_includes index_view, "icon_only: true"
    refute_includes index_view, "id=\"notifications-list\" class=\"flex flex-col gap-6\""
    assert_includes page_view, "notification_sections.flat_map(&:groups)"
    assert_includes page_view, "recording_studio_notifications/notifications/group"
    assert_includes page_view, "divide-y divide-(--surface-border-color)"
    assert_includes group_partial, "notification_group_dom_id(group)"
    assert_includes group_partial, "recording-studio-notifications--accordion-open"
    assert_includes group_partial, "FlatPack::List::Component.new(spacing: :dense, class: \"space-y-0\")"
    assert_includes group_partial, "FlatPack::Accordion::Component.new"
    assert_includes group_partial, "left_slot: notification_group_leading_icon(group)"
    assert_includes group_partial, "group.notification_type_label"
    assert_includes group_partial, "group.period_label"
    assert_includes group_partial, "'unread' if unread"
    refute_includes group_partial, "Mark all read"
    refute_includes group_partial, "list-item-active-background-color"
    assert_includes group_partial, "[&_[data-flat-pack--accordion-target=trigger]]:px-6"
    assert_includes group_partial, "[&_[data-flat-pack--accordion-target=trigger]]:py-6"
    assert_includes group_partial, "[&_[data-flat-pack--accordion-target=trigger]]:min-h-[54px]"
    assert_includes group_partial, "[&_[data-flat-pack--accordion-target=content][aria-expanded=true]]:!max-h-none"
    assert_includes group_partial, "!border-0"
    assert_includes group_partial, "group.notifications.first(group_notifications_per_page)"
    assert_includes group_partial, "notifications/group_next_page"
    refute_includes page_view, "<h2"
    assert_includes notification_partial, "class: \"mb-0 p-6 py-6 px-6\""
    assert_includes notification_partial, "active: false"
    refute_includes notification_partial, "active: notification.unread?"
    assert_includes notification_partial, 'notification.unread? ? "font-semibold" : "font-normal"'
    assert_includes(
      notification_partial,
      'title_color = notification.unread? ? "text-(--surface-content-color)" : "text-(--surface-muted-content-color)"'
    )
    assert_includes notification_partial, "truncate text-sm <%= weight %> <%= title_color %>"
    assert_includes notification_partial, "text-xs <%= weight %>"
    assert_includes notification_partial, 'class: "text-sm #{weight} text-(--surface-muted-content-color) whitespace-nowrap"'
    refute_includes notification_partial, "font-medium"
    refute_includes notification_partial, "class_name:"
    assert_includes group_partial, "unread = group.unread_count.positive?"
    assert_includes group_partial, 'unread ? "font-semibold" : "font-normal"'
    assert_includes group_partial, 'title_color = unread ? "text-(--surface-content-color)" : "text-(--surface-muted-content-color)"'
    assert_includes group_partial, "block truncate <%= weight %> <%= title_color %>"
    assert_includes group_partial, "text-xs <%= weight %>"
    assert_includes group_partial, 'class: "text-sm #{weight} text-(--surface-muted-content-color) whitespace-nowrap"'
    assert_includes notification_partial, "FlatPack::Timestamp::Component.new("
    assert_includes notification_partial, "shorten_timestamp: true"
    assert_includes notifications_helper, "notification_group_badge_text"
    assert_includes notifications_helper, "notifications_t("
    assert_includes notifications_helper, '"inbox.unread_aria"'
    assert_includes notifications_helper, "bg-red-600"
    assert_includes notifications_helper, "-left-2 -top-2"
    refute_includes notifications_helper, "-right-2 -top-2"
    assert_includes notifications_helper, "UNREAD_DOT_CLASSES"
    assert_includes notifications_helper, "absolute -left-1.5 -top-1.5 h-3 w-3 rounded-full bg-red-600"
    refute_includes notifications_helper, "fp-red-dot"
    assert_includes notifications_helper, "def notification_group_next_page_dom_id(group, page)"
    assert_includes notifications_helper, "NotificationsController::GROUP_NOTIFICATIONS_PER_PAGE"
    assert_includes index_view, "notification_sections"
    refute_includes index_view, "inbox_scope: :all"
    refute_includes index_view, "inbox_scope: :current_root"
    refute_includes index_view, "Total:"
    refute_includes index_view, "Unread:"
    assert_includes initializer, "config.current_root_resolver"
    engine = File.read(File.expand_path("../lib/recording_studio_notifications/engine.rb", __dir__))
    assert_includes engine, "authorized?(actor: actor, recording: recording, role: :view)"
    refute_includes accessible_initializer, "define_unless_present.call(:view)"
  end

  def test_settings_ui_and_routes_exist_with_scoped_dropdown_layering
    routes = File.read(File.expand_path("../config/routes.rb", __dir__))
    controller = File.read(File.expand_path("../app/controllers/recording_studio_notifications/settings_controller.rb",
                                            __dir__))
    settings = File.read(File.expand_path("../app/views/recording_studio_notifications/settings/show.html.erb",
                                          __dir__))
    controller_js = File.read(File.expand_path(
                                "../app/javascript/recording_studio_notifications/controllers/notification_settings_controller.js", __dir__
                              ))
    views = Dir[File.expand_path("../app/views/recording_studio_notifications/**/*.erb", __dir__)].map do |path|
      File.read(path)
    end.join("
")

    assert_includes controller, "prepare_settings_view"
    assert_includes controller, "grouped_notification_types"
    assert_includes controller, "notification_type_category"
    assert_includes controller, "flat_notification_types"
    assert_includes controller, "channel_select_options_map"
    assert_includes controller, "selected_channels_map"
    assert_includes controller, "cadence_select_options_map"
    assert_includes controller, "selected_cadences_map"
    assert_includes controller, "Preference.set_cadence!"
    assert_includes controller, "next if preference.channel.blank?"
    assert_includes controller, ".group_by { |type| notification_type_category(type) }"
    assert_includes controller, "next false if type.key == :generic"
    assert_includes controller, "next false unless type.visible_to?(@recipient)"
    assert_includes controller,
                    "rollup_delivery_enabled? && (cadence_selectable?(type) || type.required_cadence.present?)"
    assert_includes controller, "def rollup_delivery_enabled?"
    assert_includes controller, "Array(submitted[type.key.to_s]).flatten.map(&:to_s).reject(&:blank?)"
    assert_includes controller, "selected_channels = [] if selected_channels.include?(\"__none__\")"
    assert_includes controller, "registered_optional_channels(type).map"
    refute_includes controller, "disabled: type.required_channels.include?(channel)"
    refute_includes controller, "channel_settings_help_text"
    refute_includes controller, "required_channels_by_type"
    assert_includes controller, 'Copy.t("channels.none"'
    channel_select = File.read(File.expand_path("../app/helpers/recording_studio_notifications/channel_select_helper.rb", __dir__))
    refute_includes settings, "(required)"
    assert_includes settings, "rsn-required-channel-chip"
    assert_includes settings, "notification_channel_select(type)"
    assert_includes channel_select, "chipsContainer"
    assert_includes channel_select, "FlatPack::Chip::Component"
    assert_includes channel_select, "removable: false"
    assert_includes channel_select, "data-required-channel"
    refute_includes controller_js, "removeRequiredOptions"
    refute_includes controller_js, "decorateRequiredChips"
    assert_includes settings, "recording-studio-notifications--notification-settings"
    assert_includes settings, "recording-studio-notifications--accordion-open"
    accordion_open = File.read(File.expand_path(
                                 "../app/javascript/recording_studio_notifications/controllers/accordion_open_controller.js", __dir__
                               ))
    assert_includes accordion_open, "[data-flat-pack--accordion-open='true']"
    assert_includes accordion_open, "dataset.flatPackAccordionOpen"
    refute_includes settings, "recording_studio_notifications__notification_settings_required_channels_value"
    refute_includes settings, "recording_studio_notifications__notification_settings_required_channel_tooltip_value"
    assert_includes channel_select, 'notifications_t("settings.required_channel_tooltip")'
    refute_includes controller_js, "requiredChannelTooltipValue"
    refute_includes controller_js, "This channel can't be removed"
    assert_includes routes, "resource :settings"
    assert_includes routes, "post :reset"
    assert_includes settings, 'notifications_t("settings.title")'
    assert_includes settings, 'notifications_page_heading :subtitle, notifications_t("settings.subtitle")'
    assert_includes settings, "flat_pack_page_nav(round: true, style: :default) do |nav|"
    assert_includes settings, "nav.with_back(href: notifications_path, tooltip: notifications_t(\"inbox.title\"))"
    refute_includes settings, "anchor_href:"
    refute_includes settings, "anchor_tooltip:"
    refute_includes settings, "back_href:"
    refute_includes settings, "with_close"
    assert_includes settings, "FlatPack::Accordion::Component.new"
    assert_includes settings, 'accordion.item(id: "settings-category-#{category}"'
    assert_includes settings, "FlatPack::Select::Component.new"
    assert_includes channel_select, "FlatPack::Select::Component.new"
    assert_includes settings, "@notification_type_groups.each do |category, types|"
    assert_includes settings, 'notifications_t("categories.#{category}"'
    assert_includes channel_select, 'notifications_t("settings.placeholder_required")'
    assert_includes channel_select, "disabled: registered_optional_channels(type).empty?"
    refute_includes settings, "help_text:"
    assert_includes channel_select, "multiple: true"
    assert_includes channel_select, "searchable: true"
    assert_includes settings, 'name: "cadences[#{type.key}]"'
    assert_includes channel_select, 'notifications_t("settings.channel")'
    assert_includes settings, 'notifications_t("settings.frequency")'
    assert_includes settings, 'register_page_nav notifications_t("settings.reset"), reset_settings_path, role: :secondary'
    assert_includes settings, "turbo_method: :post"
    assert_includes settings, 'notifications_t("settings.reset_confirm")'
    refute_includes settings, 'notifications_t("settings.cadence_help")'
    assert_includes settings, "mt-3 grid gap-4 md:grid-cols-2"
    assert_includes settings, "class: \"w-full\""
    refute_includes settings, 'notifications_t("settings.cadence_required"'
    assert_includes views, "FlatPack::"
    refute_includes views, "notification_bell"
    refute_includes settings, "check_box_tag"
    refute_includes settings, "hidden_field_tag"
    refute_includes settings, ".rsn-settings-accordion"
    refute_includes settings, "overflow: visible"
    refute_includes settings, "flat-pack-select-wrapper"
    assert_includes settings, "flex w-full flex-col gap-6"
    refute_includes settings, "max-w-3xl"
    refute_includes settings, "mx-auto"
  end

  def test_dummy_top_nav_uses_flatpack_notification_component
    helper = File.read(File.expand_path("../test/dummy/app/helpers/application_helper.rb", __dir__))
    top_nav = File.read(File.expand_path("../test/dummy/app/views/layouts/flat_pack/_top_nav.html.erb", __dir__))
    sidebar = File.read(File.expand_path("../test/dummy/app/views/layouts/flat_pack/_sidebar.html.erb", __dir__))
    tailwind = File.read(File.expand_path("../test/dummy/app/assets/tailwind/application.css", __dir__))
    controllers_index = File.read(File.expand_path("../test/dummy/app/javascript/controllers/index.js", __dir__))
    menu_helper = File.read(File.expand_path("../app/helpers/recording_studio_notifications/menu_helper.rb", __dir__))
    menu_helper += File.read(File.expand_path("../app/helpers/recording_studio_notifications/menu_polling.rb", __dir__))
    menu_partial = File.read(File.expand_path("../app/views/recording_studio_notifications/notifications/_menu_component.html.erb",
                                              __dir__))
    polling_controller = File.read(File.expand_path(
                                     "../app/javascript/recording_studio_notifications/controllers/notification_polling_controller.js", __dir__
                                   ))

    assert_includes helper, "include RecordingStudioNotifications::MenuHelper"
    assert_includes helper, "def demo_notification_path"
    assert_includes helper, "def demo_notifications"
    assert_includes helper, "recording_studio_notifications_async_menu(recipient: current_user, limit: limit)"
    assert_includes menu_helper, "recording-studio-notifications--notification-polling"
    assert_includes menu_helper, "recording-studio-notifications--notification-polling-url-value"
    assert_includes menu_helper, "recording-studio-notifications--notification-polling-interval-value"
    assert_includes menu_helper, "recording-studio-notifications--notification-polling-limit-value"
    assert_includes menu_helper, "recording-studio-notifications--notification-polling-count-known-value"
    assert_includes menu_helper, "menu.loading"
    assert_includes menu_partial, "FlatPack::Notification::Component"
    assert_includes menu_partial, "href: see_all_href"
    refute_includes menu_partial, "url: see_all_href"
    refute_includes helper, "def recording_studio_accessible_avatars"
    assert_includes polling_controller, "this.refreshCount()"
    assert_includes polling_controller, "this.loadMenu()"
    assert_includes polling_controller, "count_only"
    assert_includes polling_controller, "setInterval"
    refute_includes polling_controller, "this.refresh()"
    assert_includes controllers_index, 'lazyLoadControllersFrom("controllers", application)'
    refute_includes controllers_index, 'lazyLoadControllersFrom("controllers/flat_pack", application)'
    refute_includes controllers_index, 'lazyLoadControllersFrom("controllers/recording_studio_notifications", application)'
    assert_includes top_nav, "dummy_language_selector"
    assert_includes top_nav, "recording_studio_notifications_menu"
    assert_operator top_nav.index("dummy_language_selector"), :<, top_nav.index("recording_studio_notifications_menu")
    assert_includes sidebar, "RecordingStudioNotifications::VERSION"
    refute_includes sidebar, "FlatPack::VERSION"
    assert_includes tailwind, '[id^="flat-pack-notification-"][id$="-popover"] .max-h-96'
    assert_includes tailwind, "/usr/local/lib/ruby/gems/*/bundler/gems/flatpack-*/app/components/**/*.{rb,erb}"
    assert_includes tailwind, "/opt/hostedtoolcache/Ruby/*/x64/lib/ruby/gems/*/bundler/gems/flatpack-*/app/components/**/*.{rb,erb}"
  end

  def test_readme_documents_usage_and_integration
    readme = File.read(File.expand_path("../README.md", __dir__))

    assert_includes readme, "notify_each"
    assert_includes readme, "required_channels"
    assert_includes readme, "Current-root inbox behavior"
    assert_includes readme, "CaptainHook"
    assert_includes readme, "not RecordingStudio recordings or recordables"
    assert_includes readme, "recording-studio-notifications--notification-polling"
    assert_includes readme, "deliver_rollup"
    assert_includes readme, "recording_studio_notifications:deliver_rollups"
  end

  def test_commentable_hook_wires_notification
    initializer = File.read(File.expand_path("../test/dummy/config/initializers/recording_studio_commentable.rb",
                                             __dir__))
    model = File.read(File.expand_path("../test/dummy/app/models/page.rb", __dir__))

    assert_includes model, "include RecordingStudioCommentable::Commentable"
    assert_includes initializer, "RecordingStudio.configuration.hooks.after_service"
    refute_includes initializer, "RecordingStudioCommentable.configuration.hooks"
    assert_includes initializer, "RecordingStudioCommentable::Services::CreateComment"
    assert_includes initializer, "RecordingStudioNotifications.notify_fan_out"
    assert_includes initializer, "recipient_scope: :page_comment_viewers"
    assert_includes initializer, "notification_type: :page_comment"
    assert_includes initializer, 'idempotency_key: "comment-#{comment.id}"'
    assert_includes initializer, "page_path(page_recordable)"
    refute_includes initializer, "workspace_viewers"
    controller_path = "../test/dummy/app/controllers/system_notifications_controller.rb"
    controller = File.read(File.expand_path(controller_path, __dir__))
    assert_includes controller, "notify_fan_out"
    assert_includes controller, "recipient_scope: :all_users"
    refute_includes controller, "User.find_each"
  end

  def test_pages_routes_and_views_use_flatpack
    routes = File.read(File.expand_path("../test/dummy/config/routes.rb", __dir__))
    controller = File.read(File.expand_path("../test/dummy/app/controllers/pages_controller.rb", __dir__))
    index_view = File.read(File.expand_path("../test/dummy/app/views/pages/index.html.erb", __dir__))
    show_view = File.read(File.expand_path("../test/dummy/app/views/pages/show.html.erb", __dir__))

    assert_includes routes, "mount RecordingStudioCommentable::Engine"
    assert_includes routes, "resources :pages"
    assert_includes controller, "notify_workspace_users_page_created!"
    assert_includes controller, "notification_type: :page_created"
    assert_includes controller, "next if recipient == current_user"
    assert_includes index_view, "FlatPack::Table::Component"
    assert_includes index_view, '"Add Page"'
    assert_includes show_view, "FlatPack::PageTitle::Component"
    assert_includes show_view, "FlatPack::Card::Component"
    refute_includes index_view, "<style"
    refute_includes show_view, "<style"
  end

  def notification_visible?(actor, notification)
    RecordingStudioNotifications::Services::NotificationAuthorization.visible_notification?(
      actor: actor,
      notification: notification
    )
  end

  def reply_visible?(actor, notification)
    RecordingStudioNotifications::Services::NotificationAuthorization.visible_for_reply?(
      actor: actor,
      notification: notification
    )
  end

  def install_view_check(&allow)
    Object.send(:remove_const, :RecordingStudioAccessible) if defined?(RecordingStudioAccessible)
    asked = []
    fake_accessible = Module.new do
      define_singleton_method(:authorized_action?) do |**kwargs|
        asked << kwargs.fetch(:recording)
        kwargs[:action] == :view && allow.call(kwargs.fetch(:recording))
      end
    end
    Object.const_set(:RecordingStudioAccessible, fake_accessible)
    asked
  end
end
