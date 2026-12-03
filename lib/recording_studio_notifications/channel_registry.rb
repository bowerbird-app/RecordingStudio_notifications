# frozen_string_literal: true

module RecordingStudioNotifications
  class ChannelRegistry
    def initialize
      @channels = {}
      @mutex = Mutex.new
    end

    def register(key, adapter)
      normalized_key = normalize_key!(key)
      raise ArgumentError, "channel adapter must respond to deliver" unless adapter.respond_to?(:deliver)

      @mutex.synchronize { @channels[normalized_key] = adapter }
      adapter
    end

    def fetch(key)
      @mutex.synchronize { @channels.fetch(normalize_key!(key)) }
    end

    def registered?(key)
      @mutex.synchronize { @channels.key?(normalize_key!(key)) }
    rescue ArgumentError
      false
    end

    def keys
      @mutex.synchronize { @channels.keys.sort_by(&:to_s) }
    end

    def clear!
      @mutex.synchronize { @channels.clear }
    end

    private

    def normalize_key!(key)
      normalized = key.to_s.strip
      raise ArgumentError, "channel is required" if normalized.blank?

      normalized.to_sym
    end
  end

  module Channels
    class InAppAdapter
      # In-app text is drawn later, in the viewer's locale. Delivery still
      # resolves the copy in the recipient's locale so this adapter follows
      # the channel contract. Do not store that rendered text.
      def deliver(notification:, delivery:)
        rendered_content(notification)
        delivery.mark_delivered!
        notification
      end

      def deliver_rollup(notifications:, **)
        list = Array(notifications)
        with_recipient_locale(list.first&.recipient) do
          list.each { |notification| rendered_pair(notification) }
        end
        notifications
      end

      def rendered_content(notification)
        with_recipient_locale(notification.recipient) { rendered_pair(notification) }
      end

      private

      def rendered_pair(notification)
        { title: notification.title, body: notification.body }
      end

      def with_recipient_locale(recipient, &)
        RecordingStudioNotifications.with_recipient_locale(recipient, &)
      end
    end
  end
end
