# frozen_string_literal: true

RecordingStudioNotifications.configure do |config|
  # Resolve the current actor for API calls and engine controllers.
  # config.actor_resolver = -> { Current.actor }

  # Resolve the selected Recording Studio root for scope=current_root inbox filtering.
  # If your app uses RecordingStudio::RootSwitchable, include its ControllerSupport
  # in the host controller or resolve the selected root here.
  # config.current_root_resolver = ->(controller:) { controller.send(:current_root_recording) if controller.respond_to?(:current_root_recording, true) }

  # Optional override for the AdminRoot recording. The default calls
  # RecordingStudioAccessible.admin_root when Accessible is loaded.
  # Set this to nil, or a proc that returns nil, to hide :admin types and
  # make notify_admin a no-op.
  # config.admin_root_resolver = -> { RecordingStudioAccessible.admin_root }

  # Relative paths are always allowed. Add trusted hosts for absolute http(s) URLs.
  # config.allowed_url_hosts = [Rails.application.routes.default_url_options[:host]].compact

  # Notification menu polling interval in seconds.
  # Default: 60 (1 minute)
  # config.polling_interval_seconds = 60

  # Before-actions to skip on the unread poll (`menu.json?count_only=1`).
  # Use this for page work such as an onboarding redirect. Leave authentication
  # and the actor callback off the list. `authenticate_user!`, `set_current_actor`,
  # `set_recipient`, and `verify_authenticity_token` raise if listed.
  # config.menu_poll_skipped_before_actions = [:redirect_open_signup_onboarding]

  # Public unsubscribe links expire after this duration. Default: 1 year.
  # Mailers need default_url_options so unsubscribe_url is absolute.
  # config.unsubscribe_expires_in = 1.year

  # Register notification types used by your app.
  # Icons come from Heroicons v2 names. Omit icon: to default to :bell.
  # title_key, body_key, trigger_key, and params are required. sample_params
  # must include every declared param. The catalog previews that sample.
  config.notification_types.register(
    :generic,
    label_key: "recording_studio.notifications.types.generic.label",
    description_key: "recording_studio.notifications.types.generic.description",
    title_key: "recording_studio.notifications.types.generic.title",
    body_key: "recording_studio.notifications.types.generic.body",
    trigger_key: "recording_studio.notifications.types.generic.trigger",
    params: [:name],
    sample_params: { name: "Ada" },
    icon: :bell,
    default_channels: [:in_app],
    available_channels: [:in_app],
    scope: :optional_root
  )

  # Register custom channels here. The bundled :in_app channel is enabled by default.
  # config.channels.register(:custom, MyNotificationAdapter.new)
end

# Async fan-out. The scope name is what the job stores. Do not pass a relation.
# RecordingStudioNotifications.register_recipient_scope(:all_users) { User.all }
#
# RecordingStudioNotifications.notify_fan_out(
#   recipient_scope: :all_users,
#   notification_type: :generic,
#   params: { name: "Ada" },
#   idempotency_key: "hello-#{Time.current.to_date}"
# )
