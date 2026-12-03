# frozen_string_literal: true

RecordingStudioNotifications.configure do |config|
  # Optional overrides for host-app context resolution.
  # If omitted, the engine falls back to its default resolvers.
  config.actor_resolver = -> { Current.actor }
  config.current_root_resolver = lambda do |controller:|
    controller.send(:current_root_recording) if controller.respond_to?(:current_root_recording, true)
  end

  # Enable grouped cadence behavior in the dummy app, including in-app digest grouping.
  config.rollup_delivery_enabled = true

  config.notification_types.register(
    :workspace_change,
    label_key: "dummy.notifications.types.workspace_change.label",
    description_key: "dummy.notifications.types.workspace_change.description",
    category: :workspace,
    icon: :bell,
    default_channels: [:in_app],
    available_channels: %i[in_app email],
    allowed_cadences: %i[individual daily weekly monthly],
    default_cadence: :monthly,
    scope: :root
  )

  config.notification_types.register(
    :system_announcement,
    label_key: "dummy.notifications.types.system_announcement.label",
    description_key: "dummy.notifications.types.system_announcement.description",
    category: :system,
    icon: :exclamation_triangle,
    default_channels: [],
    required_channels: [:in_app],
    available_channels: %i[in_app email],
    allowed_cadences: %i[individual daily weekly],
    default_cadence: :individual,
    required_cadence: :individual,
    scope: :global
  )

  config.notification_types.register(
    :page_comment,
    label_key: "dummy.notifications.types.page_comment.label",
    description_key: "dummy.notifications.types.page_comment.description",
    category: :page,
    icon: :chat_bubble_left_ellipsis,
    default_channels: [:in_app],
    available_channels: %i[in_app email],
    allowed_cadences: %i[individual daily weekly monthly],
    default_cadence: :daily,
    scope: :optional_root
  )

  config.notification_types.register(
    :page_created,
    label_key: "dummy.notifications.types.page_created.label",
    description_key: "dummy.notifications.types.page_created.description",
    category: :page,
    icon: :document_text,
    default_channels: [:in_app],
    available_channels: %i[in_app email],
    allowed_cadences: %i[individual daily weekly],
    default_cadence: :weekly,
    scope: :root
  )

  config.notification_types.register(
    :mention,
    label_key: "dummy.notifications.types.mention.label",
    description_key: "dummy.notifications.types.mention.description",
    category: :page,
    icon: :at_symbol,
    default_channels: [:in_app],
    available_channels: %i[in_app email],
    allowed_cadences: %i[individual daily weekly],
    default_cadence: :individual,
    scope: :optional_root
  )

  config.notification_types.register(
    :approval_requested,
    label_key: "dummy.notifications.types.approval_requested.label",
    description_key: "dummy.notifications.types.approval_requested.description",
    category: :page,
    icon: :check_circle,
    default_channels: [:in_app],
    available_channels: %i[in_app email],
    allowed_cadences: %i[individual daily weekly],
    default_cadence: :individual,
    scope: :root
  )
end

RecordingStudioNotifications.register_recipient_scope(:all_users) { User.all }

RecordingStudioNotifications.register_recipient_scope(:page_comment_viewers) do |context|
  root = context.root_recording
  root ||= context.recording.root_recording if context.recording.respond_to?(:root_recording)
  next [] unless root

  RecordingStudio::Recording.kept
    .where(parent_recording_id: root.id, recordable_type: "RecordingStudio::Access")
    .filter_map { |access_recording| access_recording.recordable&.actor }
    .uniq
    .reject { |actor| actor == context.actor }
end