# frozen_string_literal: true

require "test_helper"

class RecordingStudioNotificationsTest < Minitest::Test
  def test_version_and_engine_exist
    assert_equal "0.33.0", ::RecordingStudioNotifications::VERSION
    assert_kind_of Class, ::RecordingStudioNotifications::Engine
    refute RecordingStudioNotifications.const_defined?(:Hooks)
    refute_respond_to RecordingStudioNotifications.configuration, :hooks
  end

  def test_public_api_methods_exist
    assert_respond_to RecordingStudioNotifications, :notify
    assert_respond_to RecordingStudioNotifications, :notify_each
    assert_respond_to RecordingStudioNotifications, :notify_fan_out
    assert_respond_to RecordingStudioNotifications, :notify_admin
    assert_respond_to RecordingStudioNotifications, :register_recipient_scope
    assert_respond_to RecordingStudioNotifications, :register_notification_type
    assert_respond_to RecordingStudioNotifications, :register_channel
    assert_respond_to RecordingStudioNotifications, :register_reply_handler
    assert_respond_to RecordingStudioNotifications, :replyable?
    assert_respond_to RecordingStudioNotifications, :reply_target
    assert_respond_to RecordingStudioNotifications, :handle_reply
    assert_respond_to RecordingStudioNotifications, :notification_url
    assert_respond_to RecordingStudioNotifications, :unsubscribe_url
    assert_respond_to RecordingStudioNotifications, :list_unsubscribe_headers
  end

  def test_gemspec_uses_recording_studio_notifications_identity
    gemspec_path = File.expand_path("../recording_studio_notifications.gemspec", __dir__)
    gemspec = File.read(gemspec_path)

    assert_includes gemspec, 'spec.name        = "recording_studio_notifications"'
    assert_includes gemspec, "RecordingStudioNotifications::VERSION"
    refute_includes gemspec, "GemTemplate"

    spec = Gem::Specification.load(gemspec_path)
    assert(spec.files.none? { |path| path.start_with?(".cursor/") })
    refute_includes spec.dependencies.map(&:name), "recording_studio_internationalization"
    refute_includes spec.dependencies.map(&:name), "recording_studio_admin"
    assert_includes spec.dependencies.map(&:name), "recording_studio_metrics"
    api = spec.dependencies.find { |dependency| dependency.name == "recording_studio_api" }
    assert_equal ">= 1.1, < 2.0", api.requirement.to_s
    flat_pack = spec.dependencies.find { |dependency| dependency.name == "flat_pack" }
    assert_equal ">= 0.2.33", flat_pack.requirement.to_s
    studio = spec.dependencies.find { |dependency| dependency.name == "recording_studio" }
    assert_equal ">= 7.1, < 8.0", studio.requirement.to_s
    view_component = spec.dependencies.find { |dependency| dependency.name == "view_component" }
    assert_equal ">= 4.14, < 5", view_component.requirement.to_s
    accessible = spec.dependencies.find { |dependency| dependency.name == "recording_studio_accessible" }
    assert_equal ">= 0.44.0, < 1.0", accessible.requirement.to_s
    metrics = spec.dependencies.find { |dependency| dependency.name == "recording_studio_metrics" }
    assert_equal ">= 0.9.0, < 1.0", metrics.requirement.to_s
  end

  def test_engine_routes_notifications_as_root
    routes = File.read(File.expand_path("../config/routes.rb", __dir__))

    assert_includes routes, "resources :notifications"
    assert_includes routes, "get :menu"
    assert_includes routes, "resource :settings"
    assert_includes routes, 'root "notifications#index"'
  end

  def test_migration_uses_uuid_polymorphic_columns_and_idempotency
    migration = File.read(File.expand_path("../db/migrate/20250101000001_create_recording_studio_notifications.rb",
                                           __dir__))

    assert_includes migration, "id: :uuid"
    assert_includes migration, "t.uuid :recipient_id"
    assert_includes migration, "t.uuid :actor_id"
    assert_includes migration, "t.uuid :notifiable_id"
    assert_includes migration, "idx_rsn_notifications_idempotency"
    assert_includes migration, "recording_studio_notifications_preferences"
  end

  def test_inbox_index_migration_is_partial
    migration = File.read(File.expand_path(
                            "../db/migrate/20261114090000_add_inbox_indexes_to_recording_studio_notifications_notifications.rb",
                            __dir__
                          ))

    assert_includes migration, "idx_rsn_notifications_inbox"
    assert_includes migration, "idx_rsn_notifications_unread"
    assert_includes migration, "archived_at IS NULL AND inbox = TRUE"
    assert_includes migration, "read_at IS NULL AND cleared_at IS NULL AND archived_at IS NULL AND inbox = TRUE"
    assert_includes migration, "order: { created_at: :desc, id: :desc }"
  end

  def test_dummy_app_mounts_engine_and_registers_example_types
    routes = File.read(File.expand_path("dummy/config/routes.rb", __dir__))
    initializer = File.read(File.expand_path("dummy/config/initializers/recording_studio_notifications.rb", __dir__))
    controllers_index = File.read(File.expand_path("dummy/app/javascript/controllers/index.js", __dir__))
    polling_controller = File.read(File.expand_path(
                                     "../app/javascript/recording_studio_notifications/controllers/notification_polling_controller.js", __dir__
                                   ))
    engine_importmap = File.read(File.expand_path("../config/importmap.rb", __dir__))

    assert_includes routes, "mount RecordingStudioNotifications::Engine"
    assert_includes initializer, "config.notification_types.register"
    assert_includes initializer, ":page_comment"
    assert_includes initializer, ":page_created"
    assert_includes initializer, ":mention"
    assert_includes initializer, ":approval_requested"
    assert_includes controllers_index, 'lazyLoadControllersFrom("controllers", application)'
    refute_includes controllers_index, 'lazyLoadControllersFrom("controllers/flat_pack", application)'
    refute_includes controllers_index, 'lazyLoadControllersFrom("controllers/recording_studio_admin", application)'
    refute_includes controllers_index, 'lazyLoadControllersFrom("controllers/recording_studio_notifications", application)'
    assert_includes polling_controller, "class extends Controller"
    assert_includes polling_controller, "this.refreshCount()"
    assert_includes polling_controller, "count_only"
    refute_includes polling_controller, "this.refresh()"
    assert_includes engine_importmap, 'under: "controllers/recording_studio_notifications"'
  end

  def test_unsubscribe_csrf_skip_is_limited_to_one_click
    unsubscribes = File.read(File.expand_path("../app/controllers/recording_studio_notifications/unsubscribes_controller.rb",
                                              __dir__))

    assert_includes unsubscribes, "include RecordingStudio::ControllerLayout"
    assert_includes unsubscribes, "skip_forgery_protection only: :update, if: :one_click?"
    refute_match(/^\s*skip_forgery_protection\s*$/, unsubscribes)
    show_view = File.read(File.expand_path("../app/views/recording_studio_notifications/notifications/show.html.erb",
                                           __dir__))
    helper = File.read(File.expand_path("../app/helpers/recording_studio_notifications/notifications_helper.rb",
                                        __dir__))
    assert_includes show_view, "notifications_page_heading :title, @notification.title"
    assert_includes show_view, "notification_type_label(@notification)"
    refute_includes show_view, "notification_type.humanize"
    refute_includes show_view, "ERB::Util.html_escape"
    refute_includes show_view, "html_safe"
    assert_includes helper, "ERB::Util.html_escape(text.to_s)"
    assert_includes helper, "content_for(slot, ERB::Util.html_escape(text.to_s), flush: true)"
    refute_includes helper, "html_safe"
  end

  def test_engine_views_use_flatpack_menu_component_and_scoped_settings_layering
    views = Dir[File.expand_path("../app/views/recording_studio_notifications/**/*.erb", __dir__)].map do |path|
      File.read(path)
    end.join("\n")

    assert_includes views, "FlatPack::"
    assert_includes views, "FlatPack::Notification::Component"
    assert_includes views, "FlatPack::Grid::Component.new(cols: 3"
    assert_includes views, "lg:col-span-2"
    refute_includes views, "list-item-active-background-color"
    assert_includes views, "FlatPack::Card::Component.new(border: :strong,"
    refute_includes views, "style: :outlined"
    refute_includes views, "FlatPack::PageNav::Component.new("
    refute_includes views, "Card::Component.new(style:"
    assert_includes views, "card.body do"
    assert_includes views, "anchor_href: main_app.root_path"
    refute_includes views, "anchor_url:"
    inbox = File.read(File.expand_path("../app/views/recording_studio_notifications/notifications/index.html.erb", __dir__))
    settings = File.read(File.expand_path("../app/views/recording_studio_notifications/settings/show.html.erb", __dir__))
    refute_includes inbox, "padding: :none"
    assert_includes inbox, "flat_pack_page_nav(round: true, style: :default)"
    refute_includes inbox, "anchor_href:"
    refute_includes inbox, "anchor_tooltip:"
    assert_includes settings, "flat_pack_page_nav(round: true, style: :default) do |nav|"
    assert_includes settings, "nav.with_back(href: notifications_path, tooltip: notifications_t(\"inbox.title\"))"
    refute_includes settings, "anchor_href:"
    refute_includes settings, "anchor_tooltip:"
    refute_includes settings, "with_close"
    assert_includes views, "register_page_nav notifications_t(\"inbox.clear_all\"), clear_all_notifications_path"
    assert_includes views, "register_page_nav notifications_t(\"inbox.settings\"), settings_path"
    refute_includes views, "notifications/notifications/title"
    refute_includes views, "recording_studio_page_nav_right"
    assert_includes views, "href: see_all_href"
    refute_includes views, "url: clear_all_notifications_path"
    refute_includes views, "url: see_all_href"
    refute_includes views, ".rsn-settings-accordion"
    refute_includes views, "overflow: visible"
    refute_includes views, "flat-pack-select-wrapper"
  end

  def test_dummy_security_pins_match_ci
    root = File.expand_path("..", __dir__)
    lockfile = File.read(File.join(root, "test/dummy/Gemfile.lock"))
    dummy_ruby = File.read(File.join(root, "test/dummy/.ruby-version")).strip
    gem_ruby = File.read(File.join(root, ".ruby-version")).strip
    changelog = File.read(File.join(root, "CHANGELOG.md"))

    assert_match(/^    puma \(8\.2\.1\)$/, lockfile)
    assert_match(/^    brakeman \(8\.1\.1\)$/, lockfile)
    assert_match(/^    net-ssh \(7\.3\.10\)$/, lockfile)
    assert_equal "3.3.14", dummy_ruby
    assert_equal "3.3.14", gem_ruby
    assert_includes changelog, "Dummy Puma is `8.2.1`"
    assert_includes changelog, "Dummy Brakeman is `8.1.1`"
  end

  def test_template_leftovers_are_gone
    root = File.expand_path("..", __dir__)

    refute File.exist?(File.join(root, "bin/rename_gem"))
    refute File.exist?(File.join(root, "docs/recording_studio_notifications/RENAMING.md"))
    refute File.exist?(File.join(root, "test/rename_verification_test.rb"))
    refute File.exist?(File.join(root, "test/dummy/app/javascript/controllers/hello_controller.js"))
    refute File.exist?(File.join(root, "test/dummy/.github/workflows/ci.yml"))
    refute File.exist?(File.join(root, "test/support/widen_recording_studio_requirement.rb"))
  end
end
