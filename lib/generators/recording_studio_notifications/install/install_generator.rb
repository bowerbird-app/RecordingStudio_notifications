# frozen_string_literal: true

require "rails/generators"

module RecordingStudioNotifications
  module Generators
    class InstallGenerator < Rails::Generators::Base
      source_root File.expand_path("templates", __dir__)

      desc "Installs RecordingStudioNotifications engine into your application"

      POLLING_LOADER = 'lazyLoadControllersFrom("controllers", application)'
      DOUBLED_POLLING_LOADER = 'lazyLoadControllersFrom("controllers/recording_studio_notifications", application)'

      class_option(
        :mount_path,
        type: :string,
        default: "/recording_studio_notifications",
        desc: "Route prefix used when mounting the engine"
      )

      def mount_engine
        route %(mount RecordingStudioNotifications::Engine, at: "#{options[:mount_path]}")
      end

      def copy_initializer
        template "recording_studio_notifications_initializer.rb",
                 "config/initializers/recording_studio_notifications.rb"
      end

      def add_yaml_config
        return unless yes?("Would you like to add `config/recording_studio_notifications.yml` for environment-specific settings? [y/N]")

        template "recording_studio_notifications.yml", "config/recording_studio_notifications.yml"
      end

      def add_tailwind_source
        tailwind_css_path = Rails.root.join("app/assets/tailwind/application.css")
        return show_missing_tailwind_notice unless File.exist?(tailwind_css_path)

        tailwind_content = File.read(tailwind_css_path)
        missing_lines = missing_tailwind_source_lines(tailwind_content)

        if missing_lines.empty?
          say "Tailwind already configured to include RecordingStudioNotifications and FlatPack sources.", :green
          return
        end

        if tailwind_content.include?('@import "tailwindcss"')
          inject_tailwind_sources(tailwind_css_path, missing_lines)
          return
        end

        show_manual_tailwind_notice(missing_lines)
      end

      def add_notification_polling_controller_loader
        controllers_index_path = Rails.root.join("app/javascript/controllers/index.js")

        unless File.exist?(controllers_index_path)
          say "Stimulus controller index not detected. Add this line to your controller loader:", :yellow
          say "  #{POLLING_LOADER}", :yellow
          return
        end

        controllers_index = File.read(controllers_index_path)
        unless controllers_index.include?('import { lazyLoadControllersFrom } from "@hotwired/stimulus-loading"')
          say "Could not find the Stimulus lazy loader. Add this line to your controller loader:", :yellow
          say "  #{POLLING_LOADER}", :yellow
          return
        end

        updated = polling_loader_index(controllers_index)
        return if updated == controllers_index

        File.write(controllers_index_path, updated)
        say "RecordingStudioNotifications controllers use the standard Stimulus loader.", :green
      end

      def show_readme
        readme "INSTALL.md" if behavior == :invoke
      end

      private

      def polling_loader_index(controllers_index)
        updated = controllers_index.gsub(/^[ \t]*#{Regexp.escape(DOUBLED_POLLING_LOADER)}[ \t]*\r?\n/, "")
        return updated if updated.include?(POLLING_LOADER)

        "#{updated.rstrip}\n#{POLLING_LOADER}\n"
      end

      def show_missing_tailwind_notice
        say "Tailwind CSS not detected. Skipping Tailwind configuration.", :yellow
        say "If you use Tailwind, add these lines to your Tailwind CSS config:", :yellow
        tailwind_source_lines.each do |line|
          say "  #{line}", :yellow
        end
      end

      def missing_tailwind_source_lines(tailwind_content)
        tailwind_source_lines.reject { |line| tailwind_content.include?(line) }
      end

      def inject_tailwind_sources(tailwind_css_path, missing_lines)
        inject_into_file tailwind_css_path, after: "@import \"tailwindcss\";\n" do
          "#{formatted_tailwind_source_block(missing_lines)}\n"
        end
        say "Added RecordingStudioNotifications and FlatPack sources to Tailwind CSS configuration.", :green
        say "Run 'bin/rails tailwindcss:build' to rebuild your CSS.", :green
      end

      def formatted_tailwind_source_block(missing_lines)
        notifications, others = missing_lines.partition { |line| line.include?("recording_studio_notifications") }

        [
          ("\n/* Include RecordingStudioNotifications engine views and helpers for Tailwind CSS */" if notifications.any?),
          notifications,
          ("\n/* Include FlatPack component sources for Tailwind CSS */" if others.any?),
          others
        ].flatten.compact.reject(&:empty?).join("\n")
      end

      def show_manual_tailwind_notice(missing_lines)
        say "Could not find @import \"tailwindcss\" in your Tailwind config.", :yellow
        say "Please manually add these lines to your Tailwind CSS config:", :yellow
        missing_lines.each do |line|
          say "  #{line}", :yellow
        end
      end

      def tailwind_source_lines
        [
          # From app/assets/tailwind/, Rails.root is ../../../ (not ../../).
          # Git gems live under ruby/*/bundler/gems/<name>-<hash>/, so match with *-suffixes.
          '@source "../../../vendor/bundle/ruby/*/bundler/gems/recording_studio_notifications-*/app/views/**/*.erb";',
          '@source "../../../vendor/bundle/ruby/*/bundler/gems/recording_studio_notifications-*/app/helpers/**/*.rb";',
          '@source "../../../../../../usr/local/bundle/ruby/*/bundler/gems/recording_studio_notifications-*/app/views/**/*.erb";',
          '@source "../../../../../../usr/local/bundle/ruby/*/bundler/gems/recording_studio_notifications-*/app/helpers/**/*.rb";',
          '@source "../../../vendor/bundle/ruby/*/bundler/gems/flatpack-*/app/components/**/*.{rb,erb}";',
          '@source "../../../../../../usr/local/bundle/ruby/*/bundler/gems/flatpack-*/app/components/**/*.{rb,erb}";',
          '@source "/usr/local/lib/ruby/gems/*/bundler/gems/recording_studio_notifications-*/app/views/**/*.erb";',
          '@source "/usr/local/lib/ruby/gems/*/bundler/gems/recording_studio_notifications-*/app/helpers/**/*.rb";',
          '@source "/usr/local/lib/ruby/gems/*/bundler/gems/flatpack-*/app/components/**/*.{rb,erb}";',
          '@source "/opt/hostedtoolcache/Ruby/*/x64/lib/ruby/gems/*/bundler/gems/recording_studio_notifications-*/app/views/**/*.erb";',
          '@source "/opt/hostedtoolcache/Ruby/*/x64/lib/ruby/gems/*/bundler/gems/recording_studio_notifications-*/app/helpers/**/*.rb";',
          '@source "/opt/hostedtoolcache/Ruby/*/x64/lib/ruby/gems/*/bundler/gems/flatpack-*/app/components/**/*.{rb,erb}";',
          *bundler_install_source_lines
        ]
      end

      def bundler_install_source_lines
        bundle_path = Bundler.bundle_path.to_s
        return [] if bundle_path.blank?

        [
          %(@source "#{bundle_path}/bundler/gems/recording_studio_notifications-*/app/views/**/*.erb";),
          %(@source "#{bundle_path}/bundler/gems/recording_studio_notifications-*/app/helpers/**/*.rb";),
          %(@source "#{bundle_path}/bundler/gems/flatpack-*/app/components/**/*.{rb,erb}";)
        ]
      rescue StandardError
        []
      end
    end
  end
end
