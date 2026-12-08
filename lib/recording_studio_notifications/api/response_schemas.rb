# frozen_string_literal: true

module RecordingStudioNotifications
  module Api
    module ResponseSchemas
      CHANNEL_NAMES = RecordingStudioNotifications::Configuration.new.channels.keys.map(&:to_s).freeze
      NOTIFICATION_PROPERTIES = {
        id: { type: "string", format: "uuid", description: "Notification id." },
        type: { type: "string", enum: ["notification"].freeze, description: "Always notification." },
        notification_type: { type: "string", description: "Registered notification type." },
        title: { type: "string", description: "Rendered title for the signed-in person's language." },
        body: { type: %w[string null], description: "Rendered body. Null when the type has no body." },
        url: { type: %w[string null], description: "Link for this notification. Null when none is set." },
        inbox: { type: "boolean", description: "True when the notification is in the inbox." },
        read: { type: "boolean", description: "True when read_at or cleared_at is set." },
        archived: { type: "boolean", description: "True when archived_at is set." },
        read_at: { type: %w[string null], format: "date-time", description: "When it was marked read. Null when unread." },
        archived_at: { type: %w[string null], format: "date-time", description: "When it was archived. Null otherwise." },
        cleared_at: { type: %w[string null], format: "date-time", description: "When it was cleared. Null otherwise." },
        recording_id: { type: %w[string null], format: "uuid", description: "Linked recording. Null when none." },
        root_recording_id: { type: %w[string null], format: "uuid", description: "Workspace root. Null when none." },
        created_at: { type: "string", format: "date-time", description: "When the notification was created." }
      }.freeze
      NOTIFICATION_REQUIRED = NOTIFICATION_PROPERTIES.keys.map(&:to_s).freeze
      NOTIFICATION = {
        type: "object",
        description: "Fields are #{ToolDescriptions::NOTIFICATION_FIELDS}.",
        properties: NOTIFICATION_PROPERTIES,
        required: NOTIFICATION_REQUIRED,
        additionalProperties: false
      }.freeze
      META_PROPERTIES = {
        page: { type: "integer", minimum: 1, description: "Page number. The first page is 1." },
        per_page: {
          type: "integer", minimum: 1, maximum: ToolDescriptions::PAGE_SIZE,
          description: "Page size. The default and the cap are #{ToolDescriptions::PAGE_SIZE}."
        },
        total_count: { type: "integer", minimum: 0, description: "Notifications in this inbox." },
        total_pages: { type: "integer", minimum: 1, description: "Pages at this page size." }
      }.freeze
      META = {
        type: "object",
        description: "page, per_page, total_count, and total_pages.",
        properties: META_PROPERTIES,
        required: META_PROPERTIES.keys.map(&:to_s).freeze,
        additionalProperties: false
      }.freeze
      INBOX = {
        type: "object",
        description: "records and meta. Each record has #{ToolDescriptions::NOTIFICATION_FIELDS}.",
        properties: {
          records: { type: "array", description: "Notifications on this page.", items: NOTIFICATION },
          meta: META
        },
        required: %w[records meta],
        additionalProperties: false
      }.freeze
      PREFERENCE_PROPERTIES = {
        id: { type: "string", format: "uuid", description: "Preference row id." },
        type: { type: "string", enum: ["notification_preference"].freeze, description: "Always notification_preference." },
        notification_type: { type: "string", description: "Registered notification type." },
        channel: {
          type: %w[string null], enum: (CHANNEL_NAMES + [nil]).freeze,
          description: "Registered channel. Null on a cadence row."
        },
        enabled: { type: %w[boolean null], description: "Whether that channel is on. Null on a cadence row." },
        cadence: {
          type: %w[string null], enum: (ToolDescriptions::CADENCES + [nil]).freeze,
          description: "Delivery cadence. Null on a channel row."
        }
      }.freeze
      PREFERENCE_REQUIRED = PREFERENCE_PROPERTIES.keys.map(&:to_s).freeze
      PREFERENCE = {
        type: "object",
        description: "Fields are #{ToolDescriptions::PREFERENCE_FIELDS}.",
        properties: PREFERENCE_PROPERTIES,
        required: PREFERENCE_REQUIRED,
        additionalProperties: false
      }.freeze
      PREFERENCES = {
        type: "object",
        description: "records. Each record has #{ToolDescriptions::PREFERENCE_FIELDS}.",
        properties: {
          records: { type: "array", description: "Channel rows and cadence rows for this person.", items: PREFERENCE }
        },
        required: %w[records],
        additionalProperties: false
      }.freeze

      module_function

      def documented(openapi, description, schema)
        openapi.merge(responses: json_response(description, schema))
      end

      def json_response(description, schema)
        { "200" => { description: description, content: { "application/json" => { schema: schema } } } }
      end
    end
  end
end
