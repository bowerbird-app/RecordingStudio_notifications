# frozen_string_literal: true

require_relative "api/gate"
require_relative "api/query"
require_relative "api/serialize"
require_relative "api/tool_descriptions"
require_relative "api/preference_schemas"
require_relative "api/response_schemas"
require_relative "api/inbox"
require_relative "api/show"
require_relative "api/member_action"
require_relative "api/preferences"

module RecordingStudioNotifications
  # Registers public inbox, member, and preference endpoints when Recording Studio API is loaded.
  module Api
    INDEX_NAME = "notifications_inbox"
    SHOW_NAME = "notifications_show"
    MARK_READ_NAME = "notifications_mark_read"
    MARK_UNREAD_NAME = "notifications.mark_unread"
    ARCHIVE_NAME = "notifications.archive"
    UNARCHIVE_NAME = "notifications.unarchive"
    PREFERENCES_NAME = "notifications.preferences"
    UPDATE_PREFERENCES_NAME = "notifications.update_preferences"
    INDEX_PATH = "notifications"
    # :id is a notification row, not a recording. API 0.26 raises ConfigurationError
    # unless the endpoint passes recordable_type or scope_id: false.
    # Inbox writes set required_role to view. GET stays on the view default.
    MEMBER_PATH = "notifications/:id"
    PREFERENCES_PATH = "notifications/preferences"
    RECORDABLE_TYPE = "Notification"
    # Public Configuration has no default_access. A nil operations list becomes
    # index/show/create/update/destroy. Named APIs must not get this type: their
    # api_recordable_types keys are the registry, which would skip the inbox
    # endpoints and dispatch GET notifications through ResourcesController.
    RECORDABLE_OPERATIONS = %i[index show].freeze

    ENDPOINTS = [
      {
        name: INDEX_NAME, http_verb: :get, path: INDEX_PATH, handler: Inbox,
        openapi: Inbox::OPENAPI, input_contract: Inbox::INPUT_CONTRACT
      },
      {
        name: SHOW_NAME, http_verb: :get, path: MEMBER_PATH, handler: Show,
        openapi: Show::OPENAPI, input_contract: Show::INPUT_CONTRACT, scope_id: false
      },
      {
        name: MARK_READ_NAME, http_verb: :post, path: "#{MEMBER_PATH}/mark_read", handler: MarkRead,
        openapi: MarkRead::OPENAPI, input_contract: MarkRead::INPUT_CONTRACT,
        scope_id: false, required_role: :view
      },
      {
        name: MARK_UNREAD_NAME, http_verb: :post, path: "#{MEMBER_PATH}/mark_unread", handler: MarkUnread,
        openapi: MarkUnread::OPENAPI, input_contract: MarkUnread::INPUT_CONTRACT,
        scope_id: false, required_role: :view
      },
      {
        name: ARCHIVE_NAME, http_verb: :post, path: "#{MEMBER_PATH}/archive", handler: Archive,
        openapi: Archive::OPENAPI, input_contract: Archive::INPUT_CONTRACT,
        scope_id: false, required_role: :view
      },
      {
        name: UNARCHIVE_NAME, http_verb: :post, path: "#{MEMBER_PATH}/unarchive", handler: Unarchive,
        openapi: Unarchive::OPENAPI, input_contract: Unarchive::INPUT_CONTRACT,
        scope_id: false, required_role: :view
      },
      {
        name: PREFERENCES_NAME, http_verb: :get, path: PREFERENCES_PATH, handler: Preferences,
        openapi: Preferences::OPENAPI
      },
      {
        name: UPDATE_PREFERENCES_NAME, http_verb: :patch, path: PREFERENCES_PATH, handler: UpdatePreferences,
        openapi: UpdatePreferences::OPENAPI, input_contract: UpdatePreferences::INPUT_CONTRACT,
        required_role: :view
      }
    ].freeze

    class << self
      def register!
        return unless defined?(::RecordingStudioApi)

        RecordingStudioApi.configuration.each_api do |api|
          ENDPOINTS.each { |endpoint| register_endpoint!(endpoint, api: api.name) }
        end
        register_recordable_type_api!
        true
      end

      def register_recordable_type_api!
        RecordingStudioApi.register_recordable_type_api(
          RECORDABLE_TYPE,
          api: :public,
          operations: RECORDABLE_OPERATIONS
        )
      end

      def register_endpoint!(endpoint, api:)
        existing = RecordingStudioApi.registered_endpoint(endpoint.fetch(:name), api: api)
        return if existing && existing.handler == endpoint.fetch(:handler)

        options = {
          api: api,
          http_verb: endpoint.fetch(:http_verb),
          path: endpoint.fetch(:path),
          handler: endpoint.fetch(:handler),
          openapi: endpoint.fetch(:openapi),
          input_contract: endpoint[:input_contract]
        }
        options[:scope_id] = false if endpoint[:scope_id] == false
        options[:required_role] = endpoint[:required_role] if endpoint.key?(:required_role)

        RecordingStudioApi.register_endpoint(endpoint.fetch(:name), **options)
      end
    end
  end
end
