# frozen_string_literal: true

require "recording_studio_notifications/registered_copy"

module RecordingStudioNotifications
  # Minitest assertions for gems that register notification types.
  #
  #   require "recording_studio_notifications/test_helpers"
  #
  #   class NotificationContractTest < ActiveSupport::TestCase
  #     include RecordingStudioNotifications::TestHelpers
  #   end
  module TestHelpers
    def assert_notification_types_valid(types: :all, locales: I18n.available_locales)
      listed = notification_types_for(types)
      Array(locales).each do |locale|
        listed.each { |type| assert_notification_type_valid(type, locale) }
      end
    end

    def assert_notified(type, recipient: nil, params: {})
      scope = RecordingStudioNotifications::Notification.where(notification_type: type.to_s)
      scope = scope.where(recipient: recipient) if recipient
      expected = params.to_h.transform_keys(&:to_s)
      match = scope.order(created_at: :desc).detect do |row|
        expected.all? { |key, value| row.params[key].to_s == value.to_s }
      end
      flunk("expected a #{type} notification") unless match

      match
    end

    private

    def notification_types_for(types)
      return RecordingStudioNotifications.notification_types.values if types == :all

      Array(types).map do |type|
        type.respond_to?(:title_key) ? type : RecordingStudioNotifications.notification_types.fetch(type)
      end
    end

    def assert_notification_type_valid(type, locale)
      warn("notification type #{type.key} has no trigger_key") if type.trigger_key.nil? || type.trigger_key.to_s.empty?
      assert_registered_keys_resolve(type, locale)
      assert_sample_covers_declared_params(type)
      assert_rendered_copy_has_no_placeholders(type, locale)
    end

    def assert_registered_keys_resolve(type, locale)
      %i[title_key body_key trigger_key].each do |name|
        key = type.public_send(name)
        next if key.nil? || key.to_s.empty?

        assert RegisteredCopy.key_in_locale?(key, locale),
               "notification type #{type.key} #{name} #{key.inspect} is missing in #{locale}"
      end
    end

    def assert_sample_covers_declared_params(type)
      covered = type.sample_params.keys.map(&:to_sym)
      missing = Array(type.params).map(&:to_sym) - covered
      return if missing.empty?

      flunk("sample_params for #{type.key} is missing #{missing.join(', ')}")
    end

    def assert_rendered_copy_has_no_placeholders(type, locale)
      %i[title_key body_key].each do |name|
        key = type.public_send(name)
        next if key.nil? || key.to_s.empty?

        text = I18n.t(key, **type.sample_params, locale: locale, fallback: false, raise: false, default: Translation::SENTINEL)
        refute_equal Translation::SENTINEL, text.to_s, "notification type #{type.key} #{name} is missing in #{locale}"
        refute_match(/%\{[^}]+\}/, text.to_s, "notification type #{type.key} #{name} left a placeholder in #{locale}")
      end
    end
  end
end
