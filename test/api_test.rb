# frozen_string_literal: true

require "test_helper"
require "recording_studio_api"

class ApiTest < Minitest::Test
  def test_register_is_a_noop_when_api_is_unavailable
    api = File.read(File.expand_path("../lib/recording_studio_notifications/api.rb", __dir__))

    assert_includes api, "return unless defined?(::RecordingStudioApi)"
    refute_includes api, "respond_to?(:register_endpoint"
    refute_includes api, "respond_to?(:registered_endpoint"
  end

  def test_gemspec_requires_recording_studio_api
    gemspec = File.read(File.expand_path("../recording_studio_notifications.gemspec", __dir__))
    gemfile = File.read(File.expand_path("../Gemfile", __dir__))

    assert_includes gemspec, 'spec.add_dependency "recording_studio_api", ">= 1.1", "< 2.0"'
    refute_includes gemspec, 'spec.add_development_dependency "recording_studio_api"'
    assert_includes gemfile, 'gem "recording_studio_api", "~> 1.21", github: "bowerbird-app/RecordingStudio_api", tag: "v1.21.2"'
  end

  def test_engine_registers_api_when_present
    engine = File.read(File.expand_path("../lib/recording_studio_notifications/engine.rb", __dir__))
    api = File.read(File.expand_path("../lib/recording_studio_notifications/api.rb", __dir__))
    inbox = File.read(File.expand_path("../lib/recording_studio_notifications/api/inbox.rb", __dir__))
    gate = File.read(File.expand_path("../lib/recording_studio_notifications/api/gate.rb", __dir__))
    member = File.read(File.expand_path("../lib/recording_studio_notifications/api/member_action.rb", __dir__))
    prefs = File.read(File.expand_path("../lib/recording_studio_notifications/api/preferences.rb", __dir__))
    query = File.read(File.expand_path("../lib/recording_studio_notifications/api/query.rb", __dir__))

    assert_includes engine, 'initializer "recording_studio_notifications.api"'
    assert_includes engine, "RecordingStudioNotifications::Api.register!"
    assert_includes api, "RecordingStudioApi.register_endpoint"
    assert_includes api, "RecordingStudioApi.register_recordable_type_api"
    assert_includes api, "api: :public"
    assert_includes api, "RECORDABLE_TYPE = \"Notification\""
    assert_includes api, "operations: RECORDABLE_OPERATIONS"
    refute_includes api, "api: :operations"
    assert_includes api, "RecordingStudioApi.configuration.each_api"
    refute_includes api, "already_registered?"
    assert_includes api, "return unless defined?(::RecordingStudioApi)"
    assert_includes api, "notifications_inbox"
    assert_includes api, "notifications_show"
    assert_includes api, "notifications_mark_read"
    assert_includes api, "notifications.mark_unread"
    assert_includes api, "notifications.archive"
    assert_includes api, "notifications.unarchive"
    refute_includes api, "notifications.clear"
    assert_includes api, "notifications.preferences"
    assert_includes api, "notifications.update_preferences"
    refute_includes api, "register_capability_action"
    refute File.exist?(File.expand_path("../lib/recording_studio_notifications/mcp.rb", __dir__))
    scope = File.read(File.expand_path("../lib/recording_studio_notifications/services/inbox_scope.rb", __dir__))
    assert_includes inbox, "InboxScope.relation"
    assert_includes inbox, 'inbox_scope: "current_root"'
    assert_includes inbox, "visible_notification?"
    assert_includes inbox, "authorized_root_recording_ids_supported?"
    assert_includes gate, "token_root_or_rootless?"
    assert_includes gate, "include_archived"
    assert_includes api, "scope_id: false"
    assert_includes member, "include_archived?"
    assert_includes scope, "Notification.for_recipient"
    assert_includes scope, ".active.visible_in_inbox.in_inbox"
    assert_includes scope, "authorized_root_recording_ids"
    assert_includes inbox, "title: TITLE"
    assert_includes gate, "grant.authorize!"
    assert_includes gate, "NotificationAuthorization.allowed?"
    assert_includes gate, "notification.inbox?"
    assert_includes gate, "context.params.with_indifferent_access"
    refute_includes gate, "RequestPayload"
    refute_includes gate, "Struct.new"
    refute_includes gate, "respond_to?(:request_params)"
    refute_includes gate, "to_unsafe_h"
    assert_includes member, "mark_read!"
    assert_includes member, "mark_unread!"
    assert_includes member, "archive!"
    assert_includes member, "unarchive!"
    refute_includes member, "clear!"
    assert_includes prefs, "Preference.set!"
    assert_includes prefs, "Preference.set_cadence!"
    refute_includes prefs, "manage_preferences"
    authorization = File.read(File.expand_path("../lib/recording_studio_notifications/services/notification_authorization.rb", __dir__))
    assert_includes authorization, "manage_preferences"
    refute_includes prefs, "to_unsafe_h"
    refute_includes prefs, 'attributes[:x] || attributes["x"]'
    refute_includes query, "def normalize_page"
    assert_includes query, "NotificationsController::PER_PAGE"
    refute_includes query, "DEFAULT_PER_PAGE"
    refute_includes query, "MAX_PER_PAGE"
    refute_includes gate, "Pundit"
    refute_includes inbox, "Pundit"
  end

  def test_registration_is_idempotent_and_covers_the_catalog
    registrations = []
    apis = [Struct.new(:name).new(:public), Struct.new(:name).new(:operations)]
    RecordingStudioApi.stub(:registered_endpoint, lambda { |name, api: :public, **|
      registrations.find { |entry| entry.name == name && entry.api == api }
    }) do
      RecordingStudioApi.stub(:register_endpoint, lambda { |name, api: :public, **options|
        registrations << Struct.new(:name, :api, :handler, :openapi, :http_verb, :path, :scope_id, :required_role, keyword_init: true).new(
          name: name,
          api: api,
          handler: options.fetch(:handler),
          openapi: options.fetch(:openapi),
          http_verb: options.fetch(:http_verb),
          path: options.fetch(:path),
          scope_id: options[:scope_id],
          required_role: options[:required_role]
        )
      }) do
        RecordingStudioApi.configuration.stub(:each_api, lambda { |&block|
          apis.each { |api| block.call(api) }
        }) do
          2.times { RecordingStudioNotifications::Api.register! }
        end
      end
    end

    names = registrations.map { |entry| [entry.api, entry.name] }
    expected = apis.flat_map do |api|
      RecordingStudioNotifications::Api::ENDPOINTS.map { |endpoint| [api.name, endpoint.fetch(:name)] }
    end
    assert_equal expected, names

    member_names = %w[
      notifications_show
      notifications_mark_read
      notifications.mark_unread
      notifications.archive
      notifications.unarchive
    ]
    view_role_names = %w[
      notifications_mark_read
      notifications.mark_unread
      notifications.archive
      notifications.unarchive
      notifications.update_preferences
    ]
    registrations.each do |registration|
      openapi = registration.openapi
      assert openapi[:title]
      assert openapi[:summary]
      assert openapi[:description]
      assert_equal ["Notifications"], openapi[:tags]
      if member_names.include?(registration.name)
        assert_equal false, registration.scope_id
      else
        assert_nil registration.scope_id
      end
      if view_role_names.include?(registration.name)
        assert_equal :view, registration.required_role
      else
        assert_nil registration.required_role
      end
    end
  end

  def test_registration_does_not_skip_a_foreign_handler_with_the_same_name
    calls = []
    foreign = Struct.new(:handler).new(Class.new)
    RecordingStudioApi.stub(:registered_endpoint, ->(*) { foreign }) do
      RecordingStudioApi.stub(:register_endpoint, lambda { |name, **|
        calls << name
      }) do
        RecordingStudioApi.configuration.stub(:each_api, lambda { |&block|
          block.call(Struct.new(:name).new(:public))
        }) do
          RecordingStudioNotifications::Api.register!
        end
      end
    end

    expected = RecordingStudioNotifications::Api::ENDPOINTS.map { |endpoint| endpoint.fetch(:name) }
    assert_equal expected, calls
  end

  def test_notification_tool_titles_are_action_first
    expected = {
      "notifications_inbox" => "Show Notifications",
      "notifications_show" => "Show notification",
      "notifications_mark_read" => "Mark notification read",
      "notifications.mark_unread" => "Mark notification unread",
      "notifications.archive" => "Archive notification",
      "notifications.unarchive" => "Unarchive notification",
      "notifications.preferences" => "Show notification preferences",
      "notifications.update_preferences" => "Update notification preferences"
    }
    seen = {}

    RecordingStudioApi.stub(:registered_endpoint, ->(*) {}) do
      RecordingStudioApi.stub(:register_endpoint, lambda { |name, **options|
        seen[name] = options.fetch(:openapi)
      }) do
        RecordingStudioApi.configuration.stub(:each_api, lambda { |&block|
          block.call(Struct.new(:name).new(:public))
        }) do
          RecordingStudioNotifications::Api.register!
        end
      end
    end

    assert_equal expected.keys, seen.keys
    seen.each do |name, openapi|
      title = openapi.fetch(:title)
      assert_equal expected.fetch(name), title
      assert_equal title, openapi.fetch(:summary)
      refute_match(/\ANotifications -/, title)
    end
  end

  def test_register_puts_notification_on_the_public_api_only
    type_calls = []
    RecordingStudioApi.stub(:registered_endpoint, ->(*) {}) do
      RecordingStudioApi.stub(:register_endpoint, ->(*) {}) do
        RecordingStudioApi.stub(:register_recordable_type_api, lambda { |type, **options|
          type_calls << [type, options]
        }) do
          RecordingStudioApi.configuration.stub(:each_api, lambda { |&block|
            block.call(Struct.new(:name).new(:public))
            block.call(Struct.new(:name).new(:operations))
          }) do
            2.times { RecordingStudioNotifications::Api.register! }
          end
        end
      end
    end

    assert_equal 2, type_calls.size
    type_calls.each do |type, options|
      assert_equal "Notification", type
      assert_equal :public, options.fetch(:api)
      assert_equal %i[index show], options.fetch(:operations)
    end
  end

  def test_public_notification_registration_uses_index_and_show
    RecordingStudioNotifications::Api.register!

    registration = RecordingStudioApi.recordable_registration_for("Notification", api: :public)
    assert registration
    assert_equal %i[index show].sort, registration.operations.sort
    assert_nil RecordingStudioApi.recordable_type_for_resource("notifications", api: :public)
    return unless RecordingStudioApi.configuration.api_names.include?("operations")

    assert_nil RecordingStudioApi.recordable_registration_for("Notification", api: :operations)
  end
end
