# frozen_string_literal: true

RecordingStudioNotifications.configure do |config|
  # Optional overrides for host-app context resolution.
  # If omitted, the engine falls back to its default resolvers.
  config.actor_resolver = -> { Current.actor }
  config.current_root_resolver = lambda do |controller:|
    controller.send(:current_root_recording) if controller.respond_to?(:current_root_recording, true)
  end

  # Page work that the unread poll does not need. Authentication and
  # set_current_actor stay on the poll.
  config.menu_poll_skipped_before_actions = [:prepare_signed_in_page]

  # Enable grouped cadence behavior in the dummy app, including in-app digest grouping.
  config.rollup_delivery_enabled = true

  config.notification_types.register(
    :workspace_change,
    label_key: "dummy.notifications.types.workspace_change.label",
    description_key: "dummy.notifications.types.workspace_change.description",
    title_key: "dummy.notifications.types.workspace_change.title",
    body_key: "dummy.notifications.types.workspace_change.body",
    trigger_key: "dummy.notifications.types.workspace_change.trigger",
    sample_params: { name: "Priya", workspace: "Studio Workspace" },
    params: %i[name workspace],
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
    title_key: "dummy.notifications.types.system_announcement.title",
    body_key: "dummy.notifications.types.system_announcement.body",
    trigger_key: "dummy.notifications.types.system_announcement.trigger",
    sample_params: { name: "Sam", time: "22:00" },
    params: %i[name time],
    category: :system,
    icon: :exclamation_triangle,
    default_channels: [],
    required_channels: [:in_app],
    available_channels: %i[in_app email],
    allowed_cadences: %i[individual daily weekly],
    default_cadence: :individual,
    required_cadence: :individual,
    scope: :global,
    audience: :admin
  )

  config.notification_types.register(
    :page_comment,
    label_key: "dummy.notifications.types.page_comment.label",
    description_key: "dummy.notifications.types.page_comment.description",
    title_key: "dummy.notifications.types.page_comment.title",
    body_key: "dummy.notifications.types.page_comment.body",
    trigger_key: "dummy.notifications.types.page_comment.trigger",
    sample_params: { name: "Ada", page: "Getting Started", comment: "Can we add a screenshot here?" },
    params: %i[name page comment],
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
    title_key: "dummy.notifications.types.page_created.title",
    body_key: "dummy.notifications.types.page_created.body",
    trigger_key: "dummy.notifications.types.page_created.trigger",
    sample_params: { name: "Grace", page: "Release notes", workspace: "Studio Workspace" },
    params: %i[name page workspace],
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
    title_key: "dummy.notifications.types.mention.title",
    body_key: "dummy.notifications.types.mention.body",
    trigger_key: "dummy.notifications.types.mention.trigger",
    sample_params: { name: "Riley", page: "Roadmap" },
    params: %i[name page],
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
    title_key: "dummy.notifications.types.approval_requested.title",
    body_key: "dummy.notifications.types.approval_requested.body",
    trigger_key: "dummy.notifications.types.approval_requested.trigger",
    sample_params: { name: "Mateo", page: "Pricing update" },
    params: %i[name page],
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