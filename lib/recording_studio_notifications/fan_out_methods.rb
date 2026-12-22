# frozen_string_literal: true

module RecordingStudioNotifications
  module FanOutMethods
    def notify_fan_out(...)
      Services::FanOut.enqueue(...)
    end

    def notify_admin(notification_type:, idempotency_key:, **attributes)
      type = notification_types[notification_type]
      raise ArgumentError, "notification_type must be a registered admin type" unless type&.admin?

      admin_root = configuration.resolve_admin_root
      return if admin_root.nil?

      notify_fan_out(
        recipient_scope: :admin_root,
        notification_type: notification_type,
        idempotency_key: idempotency_key,
        root_recording: admin_root,
        **attributes.except(:root_recording, :recipient_scope)
      )
    end

    def register_recipient_scope(...)
      configuration.recipient_scopes.register(...)
    end
  end
end
