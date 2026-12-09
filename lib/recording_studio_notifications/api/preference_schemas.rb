# frozen_string_literal: true

module RecordingStudioNotifications
  module Api
    module PreferenceSchemas
      CHANNEL_NAMES = RecordingStudioNotifications::Configuration.new.channels.keys.map(&:to_s).freeze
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
      PREFERENCE = {
        type: "object",
        description: "Fields are #{ToolDescriptions::PREFERENCE_FIELDS}.",
        properties: PREFERENCE_PROPERTIES,
        required: PREFERENCE_PROPERTIES.keys.map(&:to_s).freeze,
        additionalProperties: false
      }.freeze
      CHANNEL_SETTING_PROPERTIES = {
        channel: { type: "string", description: "Channel this type allows." },
        required: { type: "boolean", description: "True when this channel is always delivered." },
        enabled: { type: "boolean", description: "Whether this channel is on for this person." },
        saved: {
          type: "boolean",
          description: "True when a preference row exists. False when enabled is the default."
        }
      }.freeze
      CHANNEL_SETTING = {
        type: "object",
        description: "Fields are #{ToolDescriptions::CHANNEL_SETTING_FIELDS}.",
        properties: CHANNEL_SETTING_PROPERTIES,
        required: CHANNEL_SETTING_PROPERTIES.keys.map(&:to_s).freeze,
        additionalProperties: false
      }.freeze
      NOTIFICATION_TYPE_SETTING_PROPERTIES = {
        notification_type: { type: "string", description: "Registered notification type." },
        channels: {
          type: "array",
          description: "Channels this type allows. Each item has #{ToolDescriptions::CHANNEL_SETTING_FIELDS}.",
          items: CHANNEL_SETTING
        },
        allowed_cadences: {
          type: "array",
          description: "Cadence values this type accepts.",
          items: { type: "string", enum: ToolDescriptions::CADENCES }
        },
        cadence: {
          type: %w[string null], enum: (ToolDescriptions::CADENCES + [nil]).freeze,
          description: "Current cadence. The default when cadence_saved is false."
        },
        cadence_saved: {
          type: "boolean",
          description: "True when a cadence row exists. False when cadence is the default."
        }
      }.freeze
      NOTIFICATION_TYPE_SETTING = {
        type: "object",
        description: "Fields are #{ToolDescriptions::PREFERENCE_TYPE_FIELDS}.",
        properties: NOTIFICATION_TYPE_SETTING_PROPERTIES,
        required: NOTIFICATION_TYPE_SETTING_PROPERTIES.keys.map(&:to_s).freeze,
        additionalProperties: false
      }.freeze
      PREFERENCES = {
        type: "object",
        description: "records and notification_types. Each record has #{ToolDescriptions::PREFERENCE_FIELDS}. " \
                     "Each notification_types item has #{ToolDescriptions::PREFERENCE_TYPE_FIELDS}.",
        properties: {
          records: { type: "array", description: "Channel rows and cadence rows for this person.", items: PREFERENCE },
          notification_types: {
            type: "array",
            description: "Registered types this person may manage.",
            items: NOTIFICATION_TYPE_SETTING
          }
        },
        required: %w[records notification_types],
        additionalProperties: false
      }.freeze
    end
  end
end
