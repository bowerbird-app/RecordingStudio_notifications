# frozen_string_literal: true

module RecordingStudioNotifications
  class Engine < ::Rails::Engine
    isolate_namespace RecordingStudioNotifications

    initializer "recording_studio_notifications.assets" do |app|
      app.config.assets.paths << root.join("app/javascript") if app.config.respond_to?(:assets)
    end

    initializer "recording_studio_notifications.importmap", before: "importmap" do |app|
      next unless app.config.respond_to?(:importmap)

      app.config.importmap.paths << root.join("config/importmap.rb")
    end

    class << self
      private

      def record_accessible_actions
        return unless defined?(RecordingStudioAccessible)
        return unless RecordingStudioAccessible.respond_to?(:register_action)

        register_notifications_accessible_actions
        define_notifications_accessible_defaults
      end

      def register_notifications_accessible_actions
        RecordingStudioAccessible.register_action(
          :view_notifications,
          label: "View notifications",
          description: "View in-app notifications for the current actor.",
          source: "recording_studio_notifications",
          recording_required: false
        )
        RecordingStudioAccessible.register_action(
          :"recording_studio_notifications.manage_preferences",
          label: "Manage notification preferences",
          description: "Manage RecordingStudioNotifications channel preferences.",
          source: "recording_studio_notifications",
          recording_required: false
        )
        RecordingStudioAccessible.register_action(
          :view,
          label: "View",
          description: "View a recording. Root-scoped notifications stay visible when this passes.",
          source: "recording_studio_notifications",
          recording_required: true
        )
      end

      def define_notifications_accessible_defaults
        define_default_identity_accessible_action(:view_notifications)
        define_default_identity_accessible_action(:"recording_studio_notifications.manage_preferences")
        define_default_view_accessible_action
      end

      def define_default_identity_accessible_action(action)
        define_default_accessible_action(action) do |actor:, context: {}, **|
          recipient = context[:recipient]
          actor.present? && recipient.present? &&
            actor.instance_of?(recipient.class) &&
            actor.id.to_s == recipient.id.to_s
        end
      end

      def define_default_view_accessible_action
        define_default_accessible_action(:view) do |actor:, recording:, **|
          next false unless actor && recording
          next false unless RecordingStudioAccessible.respond_to?(:authorized?)

          RecordingStudioAccessible.authorized?(actor: actor, recording: recording, role: :view)
        end
      end

      def define_default_accessible_action(action, &)
        return unless RecordingStudioAccessible.respond_to?(:define_action)
        return if RecordingStudioAccessible.respond_to?(:action_defined?) &&
                  RecordingStudioAccessible.action_defined?(action)

        RecordingStudioAccessible.define_action(action, &)
      end
    end

    initializer "recording_studio_notifications.load_config" do |app|
      # Load config/recording_studio_notifications.yml via Rails config_for if present
      if app.respond_to?(:config_for)
        begin
          yaml = begin
            app.config_for(:recording_studio_notifications)
          rescue StandardError
            nil
          end
          RecordingStudioNotifications.configuration.merge!(yaml) if yaml.respond_to?(:each)
        rescue StandardError => _e
          # ignore load errors; host app can provide initializer overrides
        end
      end

      # Merge Rails.application.config.x.recording_studio_notifications if present
      if app.config.respond_to?(:x) && app.config.x.respond_to?(:recording_studio_notifications)
        xcfg = app.config.x.recording_studio_notifications
        if xcfg.respond_to?(:to_h)
          RecordingStudioNotifications.configuration.merge!(xcfg.to_h)
        else
          begin
            # try converting OrderedOptions
            hash = {}
            xcfg.each_pair { |k, v| hash[k] = v } if xcfg.respond_to?(:each_pair)
            RecordingStudioNotifications.configuration.merge!(hash) if hash&.any?
          rescue StandardError => _e
            # ignore
          end
        end
      end
    end

    initializer "recording_studio_notifications.record_accessible_actions",
                after: "recording_studio_notifications.load_config" do |_app|
      RecordingStudioNotifications::Engine.send(:record_accessible_actions)
    end

    initializer "recording_studio_notifications.menu_poll" do
      config.to_prepare { RecordingStudioNotifications::MenuPollsController.apply_skipped_before_actions! }
    end

    initializer "recording_studio_notifications.metrics" do
      config.to_prepare { RecordingStudioNotifications::Metrics.register! }
    end

    initializer "recording_studio_notifications.api" do
      config.to_prepare { RecordingStudioNotifications::Api.register! }
    end

    initializer "recording_studio_notifications.mcp", after: "recording_studio_notifications.api" do
      config.to_prepare { RecordingStudioNotifications::McpCopy.register! }
    end

    initializer "recording_studio_notifications.register_admin_capabilities",
                after: "recording_studio_notifications.load_config" do |_app|
      next unless defined?(RecordingStudioAdmin)

      require "recording_studio_notifications/admin/analytics"
      require "recording_studio_notifications/admin/analytics_counts"
      require "recording_studio_notifications/admin/analytics_activity"
      require "recording_studio_notifications/admin/analytics_activity_support"
      require "recording_studio_notifications/admin/analytics_types"
      require "recording_studio_notifications/admin/failed_deliveries_chart"
      require "recording_studio_notifications/admin/failed_deliveries_screen_chart"
      require "recording_studio_notifications/admin/failed_deliveries_widget"
      require "recording_studio_notifications/admin/failed_deliveries_screen"
      require "recording_studio_notifications/admin/notifications_over_time_widget"
      require "recording_studio_notifications/admin/top_notification_types_widget"
      require "recording_studio_notifications/admin/read_rate_widget"
      require "recording_studio_notifications/admin/deliveries_by_channel_widget"
      require "recording_studio_notifications/admin/notification_activity_screen"
      require "recording_studio_notifications/admin/notification_types_screen"
      require "recording_studio_notifications/admin/notification_catalog_screen"
      require "recording_studio_notifications/admin/all_notifications_screen"
      require "recording_studio_notifications/admin/all_notifications_section"

      config.to_prepare do
        RecordingStudioAdmin.register_widget(RecordingStudioNotifications::Admin::FailedDeliveriesWidget)
        RecordingStudioAdmin.register_widget(RecordingStudioNotifications::Admin::NotificationsOverTimeWidget)
        RecordingStudioAdmin.register_widget(RecordingStudioNotifications::Admin::TopNotificationTypesWidget)
        RecordingStudioAdmin.register_widget(RecordingStudioNotifications::Admin::ReadRateWidget)
        RecordingStudioAdmin.register_widget(RecordingStudioNotifications::Admin::DeliveriesByChannelWidget)
        RecordingStudioAdmin.register_screen(RecordingStudioNotifications::Admin::FailedDeliveriesScreen)
        RecordingStudioAdmin.register_screen(RecordingStudioNotifications::Admin::AllNotificationsScreen)
        RecordingStudioAdmin.register_screen(RecordingStudioNotifications::Admin::NotificationActivityScreen)
        RecordingStudioAdmin.register_screen(RecordingStudioNotifications::Admin::NotificationTypesScreen)
        RecordingStudioAdmin.register_screen(RecordingStudioNotifications::Admin::NotificationCatalogScreen)
        RecordingStudioAdmin.register_section(RecordingStudioNotifications::Admin::AllNotificationsSection)
      end
    end
  end
end
