# frozen_string_literal: true

return unless defined?(RecordingStudioAdmin)

module RecordingStudioNotifications
  module Admin
    class NotificationCatalogScreen < RecordingStudioAdmin::Screen
      Row = Data.define(:type, :example)

      # Admin reads a select default with to_s on each request. The host's
      # default locale is not set yet when this file loads.
      module DefaultLocale
        def self.to_s = I18n.default_locale.to_s
      end

      key "recording_studio_notifications_notification_catalog"
      icon :bell
      blast_radius :site
      title { Copy.t("admin.notification_catalog.title", default: "Notification catalog") }
      subtitle do
        Copy.t("admin.notification_catalog.subtitle", default: "What each notification says, and when it goes out")
      end

      query { |_context| NotificationCatalogScreen.rows }

      filter_presentation :inline
      filter :locale,
             label: -> { Copy.t("admin.notification_catalog.filters.locale", default: "Language") },
             options: -> { I18n.available_locales.map(&:to_s) },
             default: DefaultLocale

      table do
        title Copy.t("admin.notification_catalog.table", default: "Types")
        column :type,
               title: Copy.t("admin.notification_catalog.columns.type", default: "Type"),
               sortable: false,
               value: ->(row, context) { row.type.localized_label(locale: NotificationCatalogScreen.locale(context)) }
        column :trigger,
               title: Copy.t("admin.notification_catalog.columns.trigger", default: "When it's sent"),
               sortable: false,
               value: ->(row, context) { NotificationCatalogScreen.trigger_text(row.type, context) }
        column :title,
               title: Copy.t("admin.notification_catalog.columns.title", default: "Title"),
               sortable: false,
               value: ->(row, context) { NotificationCatalogScreen.example_text(row, :title_key, context) }
        column :body,
               title: Copy.t("admin.notification_catalog.columns.body", default: "Body"),
               sortable: false,
               value: ->(row, context) { NotificationCatalogScreen.example_text(row, :body_key, context) }
        column :channels,
               title: Copy.t("admin.notification_catalog.columns.channels", default: "Channels"),
               sortable: false,
               value: ->(row, context) { NotificationCatalogScreen.channels_text(row.type, context) }
        column :cadence,
               title: Copy.t("admin.notification_catalog.columns.cadence", default: "Cadence"),
               sortable: false,
               value: ->(row, context) { NotificationCatalogScreen.cadence_text(row.type, context) }
      end

      class << self
        def rows
          types = RecordingStudioNotifications.notification_types.values
          examples = newest_examples(types.reject { |type| type.title_key && type.body_key })
          types.map { |type| Row.new(type: type, example: examples[type.key.to_s]) }
        end

        def locale(context)
          requested = context.filter_value(:locale).to_s
          I18n.available_locales.map(&:to_s).include?(requested) ? requested.to_sym : I18n.default_locale
        end

        def trigger_text(type, context)
          locale = locale(context)
          return Translation.display(type.trigger_key, {}, locale: locale) if type.trigger_key

          Copy.t("admin.notification_catalog.no_trigger", locale: locale, default: "No trigger described")
        end

        def example_text(row, key_name, context)
          locale = locale(context)
          declared = row.type.public_send(key_name)
          return Translation.display(declared, row.type.sample_params, locale: locale) if declared

          stored = row.example&.public_send(key_name)
          return Translation.display(stored, row.example.translation_params, locale: locale) if stored.present?

          Copy.t("admin.notification_catalog.no_example", locale: locale, default: "No example yet")
        end

        def channels_text(type, context)
          locale = locale(context)
          default_channels = label_list("channels", type.default_channels, locale)
          required_channels = label_list("channels", type.required_channels, locale)
          Copy.t(
            "admin.notification_catalog.channels_value",
            locale: locale,
            default_channels: default_channels,
            required_channels: required_channels,
            default: "Default: #{default_channels}. Required: #{required_channels}."
          )
        end

        def cadence_text(type, context)
          locale = locale(context)
          default_cadence = label_list("cadences", [type.default_cadence], locale)
          allowed_cadences = label_list("cadences", type.allowed_cadences, locale)
          Copy.t(
            "admin.notification_catalog.cadence_value",
            locale: locale,
            default_cadence: default_cadence,
            allowed_cadences: allowed_cadences,
            default: "Default: #{default_cadence}. Allowed: #{allowed_cadences}."
          )
        end

        private

        def newest_examples(types)
          return {} if types.empty?

          RecordingStudioNotifications::Notification
            .where(notification_type: types.map { |type| type.key.to_s })
            .select("DISTINCT ON (notification_type) #{RecordingStudioNotifications::Notification.quoted_table_name}.*")
            .order(:notification_type)
            .newest_first
            .index_by(&:notification_type)
        end

        def label_list(group, names, locale)
          return Copy.t("channels.none", locale: locale, default: "None") if Array(names).empty?

          Array(names).map { |name| Copy.t("#{group}.#{name}", locale: locale, default: name.to_s.humanize) }.join(", ")
        end
      end
    end
  end
end
