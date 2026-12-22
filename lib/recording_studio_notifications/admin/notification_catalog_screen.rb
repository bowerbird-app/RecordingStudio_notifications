# frozen_string_literal: true

return unless defined?(RecordingStudioAdmin)

module RecordingStudioNotifications
  module Admin
    class NotificationCatalogScreen < RecordingStudioAdmin::Screen
      Row = Data.define(:type)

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
        column :audience, title: Copy.t("admin.notification_catalog.columns.audience", default: "Audience"),
                          sortable: false, value: ->(row, context) { NotificationCatalogScreen.audience_text(row.type, context) }
        column :trigger,
               title: Copy.t("admin.notification_catalog.columns.trigger", default: "When it's sent"),
               sortable: false,
               value: ->(row, context) { NotificationCatalogScreen.trigger_text(row.type, context) }
        column :title,
               title: Copy.t("admin.notification_catalog.columns.title", default: "Title"),
               sortable: false,
               value: ->(row, context) { NotificationCatalogScreen.example_text(row.type, :title_key, context) }
        column :body,
               title: Copy.t("admin.notification_catalog.columns.body", default: "Body"),
               sortable: false,
               value: ->(row, context) { NotificationCatalogScreen.example_text(row.type, :body_key, context) }
        column :channels,
               title: Copy.t("admin.notification_catalog.columns.channels", default: "Channels"),
               sortable: false,
               value: ->(row, context) { NotificationCatalogScreen.channels_text(row.type, context) }
        column :cadence,
               title: Copy.t("admin.notification_catalog.columns.cadence", default: "Cadence"),
               sortable: false,
               value: ->(row, context) { NotificationCatalogScreen.cadence_text(row.type, context) }
        column :translation,
               title: Copy.t("admin.notification_catalog.columns.translation", default: "Translation"),
               sortable: false,
               value: ->(row, context) { NotificationCatalogScreen.translation_marker(row.type, context) }
      end

      class << self
        def rows
          RecordingStudioNotifications.notification_types.values.map { |type| Row.new(type: type) }
        end

        def locale(context)
          requested = context.filter_value(:locale).to_s
          I18n.available_locales.map(&:to_s).include?(requested) ? requested.to_sym : I18n.default_locale
        end

        def trigger_text(type, context)
          Translation.display(type.trigger_key, {}, locale: locale(context))
        end

        def audience_text(type, context)
          locale = locale(context)
          Copy.t("audiences.#{type.audience}", locale: locale, default: type.audience.to_s.humanize)
        end

        def example_text(type, key_name, context)
          Translation.display(type.public_send(key_name), type.sample_params, locale: locale(context))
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

        def translation_marker(type, context)
          locale = locale(context)
          return "" if type.missing_translation_keys(locale).empty?

          Copy.t("admin.notification_catalog.missing_translation", locale: locale, default: "Missing translation")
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

        def label_list(group, names, locale)
          return Copy.t("channels.none", locale: locale, default: "None") if Array(names).empty?

          Array(names).map { |name| Copy.t("#{group}.#{name}", locale: locale, default: name.to_s.humanize) }.join(", ")
        end
      end
    end
  end
end
