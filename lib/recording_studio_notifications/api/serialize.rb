# frozen_string_literal: true

module RecordingStudioNotifications
  module Api
    module Serialize
      module_function

      def notification(record)
        {
          id: record.id,
          type: "notification",
          notification_type: record.notification_type,
          title: record.title,
          body: record.body,
          url: record.url,
          inbox: record.inbox,
          read: record.read?,
          archived: record.archived?,
          read_at: record.read_at,
          archived_at: record.archived_at,
          cleared_at: record.cleared_at,
          recording_id: record.recording_id,
          root_recording_id: record.root_recording_id,
          created_at: record.created_at
        }
      end

      def channel_preference(record)
        {
          id: record.id,
          type: "notification_preference",
          notification_type: record.notification_type,
          channel: record.channel,
          enabled: record.enabled,
          cadence: record.cadence
        }
      end

      def preferences(recipient:, root_recording: nil)
        catalog = Services::PreferenceCatalog.new(recipient: recipient, root_recording: root_recording)
        rows = Preference.for_recipient(recipient).to_a
        {
          records: rows.map { |row| channel_preference(row) },
          notification_types: catalog.types.map { |type| notification_type_setting(type, rows, catalog) }
        }
      end

      def notification_type_setting(type, rows, catalog)
        type_key = type.key.to_s
        type_rows = rows.select { |row| row.notification_type == type_key }
        cadence_row = type_rows.find { |row| row.channel.nil? }
        {
          notification_type: type_key,
          channels: catalog.allowed_channel_keys(type).map { |channel| channel_setting(type, type_rows, channel) },
          allowed_cadences: Array(type.allowed_cadences).map(&:to_s),
          cadence: current_cadence(type, cadence_row),
          cadence_saved: cadence_row.present?
        }
      end

      def channel_setting(type, type_rows, channel)
        channel_key = channel.to_s
        required = type.required_channels.map(&:to_s).include?(channel_key)
        row = type_rows.find { |item| item.channel == channel_key }
        defaults = RecordingStudioNotifications.configuration.effective_default_channels_for(type).map(&:to_s)
        default_enabled = required || defaults.include?(channel_key)
        {
          channel: channel_key,
          required: required,
          enabled: row ? row.enabled? : default_enabled,
          saved: row.present?
        }
      end

      def current_cadence(type, cadence_row)
        return type.required_cadence.to_s if type.required_cadence

        (cadence_row ? cadence_row.cadence : type.default_cadence).to_s
      end
    end
  end
end
