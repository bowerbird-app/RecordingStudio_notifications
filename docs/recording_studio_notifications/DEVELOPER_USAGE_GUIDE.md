# RecordingStudioNotifications Developer Usage Guide

This guide is a practical, end-to-end walkthrough for host app developers using the `recording_studio_notifications` gem.

It covers:

- Installation and engine mount
- Notification type registration
- Recording Studio root and recordable setup considerations
- How to create notifications safely
- How to mark notifications read/unread/archive
- How channel preferences work
- Authorization behavior
- Jobs, delivery adapters, and instrumentation
- JSON API endpoints when Recording Studio API is loaded
- Troubleshooting and implementation patterns

## 1. What This Gem Does

`RecordingStudioNotifications` is a mountable Rails engine that stores and delivers notifications in a root-aware, idempotent way.

Important design points:

- Notifications are stored in the engine tables, not as Recording Studio recordings.
- You can still attach a notification to Recording Studio context using `recording` and `root_recording`.
- Inbox view is current-root focused and still includes global/rootless notifications.
- Top-nav menu refresh is async and polls a JSON endpoint.
- Notification creation is idempotent via `idempotency_key`.
- Delivery is channel-based, with built-in `:in_app` and support for custom channels.
- A channel can hand a recipient's reply back to the gem that owns the notification type. This gem does not depend on that channel or on that gem.

## 2. Install In A Host App

Add the gem:

```ruby
# Gemfile
gem "recording_studio_notifications"
```

Install and migrate:

```bash
bin/rails generate recording_studio_notifications:install
bin/rails generate recording_studio_notifications:migrations
bin/rails db:migrate
```

The install generator mounts the engine (default mount path is `/recording_studio_notifications`).

You can mount manually too:

```ruby
# config/routes.rb
Rails.application.routes.draw do
  mount RecordingStudioNotifications::Engine, at: "/notifications"
end
```

Once mounted, engine-internal routes include:

- `GET /notifications` (index)
- `GET /notifications/menu` (async menu JSON payload)
- `GET /notifications/:id` (show)
- `GET /notifications/:id/open` (mark read, switch current root when Root Switchable is loaded and the row belongs to another root, then redirect)
- `PATCH /notifications/:id/mark_read`
- `PATCH /notifications/:id/mark_unread`
- `PATCH /notifications/:id/archive`
- `PATCH /notifications/:id/unarchive`
- `GET /settings`
- `GET /settings/:type_key/edit`
- `PATCH /settings/:type_key`
- `POST /settings/reset`

Note: the final full URL depends on your mount path.

## 3a. Internationalization

Customer screens and Admin chrome (All notifications, its analytics widgets,
Notification activity, Notification types, and the failed-deliveries widget and
screen) use Rails I18n under `recording_studio.notifications.*`. The gem ships
English only. Hosts add other languages in their own locale files. Do not add
`RecordingStudio_Internationalization` to this gem; install it in the host if
you want a language selector.

The show subtitle looks up `types.<key>` and falls back to the label passed to
`register`. Category names use `categories.<key>`, including `categories.system`
for the built-in generic type. Inbox counts use `one` and `other` on
`inbox.count`, `inbox.unread`, and `inbox.unread_aria`. `inbox.heading`
interpolates those phrases. Compact dates use `formats.compact_day`,
`formats.compact_month`, and `formats.compact_day_with_year` so a host can
change the order.

All notifications stays a site-wide list of root-scoped and global rows. Its
type filter limits that list. The analytics widgets use Admin's widget time
range (`last_7_days`, `last_30_days`, `last_90_days`, default 30). Daily
created counts come from `notifications.sent_over_time`. Type, read-rate, and
channel counts are aggregates. Notification activity can filter or split by
type, channel, and global versus root. Notification types links each row back
to All notifications for that type. Admin is optional.

Stored notification titles and bodies stay as written. Notification,
Preference, and Delivery validation messages stay English literals so
DeliveryJob / RollupDeliveryJob `mark_failed!` persists that exact English in
`error_message` regardless of locale. Admin table column headers are stored as
strings when the screen class loads. Older screens pass literal English. The
analytics screens pass `Copy.t`, so the header is the English string resolved
at boot. Accessible action labels and Metrics titles stay English at
registration.

## 3. Configure The Engine

The install generator creates an initializer. A practical starting point:

```ruby
# config/initializers/recording_studio_notifications.rb
RecordingStudioNotifications.configure do |config|
  # Resolve current actor for service calls and controller authorization fallback.
  config.actor_resolver = -> { Current.actor if defined?(Current) }

  # Resolve currently selected root recording for inbox scope=current_root.
  config.current_root_resolver = ->(controller:) do
    controller.send(:current_root_recording) if controller.respond_to?(:current_root_recording, true)
  end

  # Optional AdminRoot override. Defaults to RecordingStudioAccessible.admin_root.
  # config.admin_root_resolver = -> { RecordingStudioAccessible.admin_root }

  # Relative URLs are always allowed. Add hosts if you use absolute URLs.
  config.allowed_url_hosts = [Rails.application.routes.default_url_options[:host]].compact

  # Delivery defaults.
  config.default_channels = [:in_app]
  config.auto_default_channels = []
  config.default_channel_overrides = {}
  config.deliver_later = true
  config.queue_name = :default
  config.raise_on_delivery_error = false

  # Async notification menu polling interval (seconds).
  config.polling_interval_seconds = 60
end
```

## 4. Register Notification Types (Registration)

Before you call `notify`, register the notification type. This is the key contract that defines scope and channel behavior.

```ruby
# config/initializers/recording_studio_notifications.rb
RecordingStudioNotifications.configure do |config|
  config.notification_types.register(
    :page_comment,
    label_key: "my_app.notifications.page_comment.label",
    description_key: "my_app.notifications.page_comment.description",
    default_channels: [:in_app],
    required_channels: [],
    available_channels: [:in_app, :email],
    scope: :root,
    audience: :user,
    creation_action: :create_page_comment_notification
  )
end
```

Scope options:

- `:global` means rootless only (`root_recording` must be blank).
- `:root` means root required.
- `:optional_root` means either root-scoped or rootless.

`audience:` is optional. It defaults to `:user`. Pass `:admin` for staff kinds. Settings tags those rows Admin, and the Admin catalog lists the audience. `category:` stays the topic group. An `:admin` type stays off settings and preference writes unless the recipient can view the AdminRoot. That recording comes from `RecordingStudioAccessible.admin_root` unless the host overrides `config.admin_root_resolver`.

Channel options:

- `required_channels`: always delivered, cannot be disabled by preferences.
- `available_channels`: total channel set for that type.
- `default_channels`: initial optional channel selection when none is explicitly passed.
- Unregistered optional channels are skipped. A missing required channel still raises.
- Host `auto_default_channels` and `default_channel_overrides` change the effective defaults. Saved preferences still win.

## 5. Recording Studio / Recordable Setup (What Is Required?)

Short answer:

- This gem does not require you to make notifications themselves recordables.
- You only need Recording Studio context if your notification type or UX needs root-scoped behavior.

How context is derived:

- You may pass `root_recording` directly.
- Or pass `recording` and let root be resolved.
- Or pass `notifiable` (recordable model) and let root be resolved.
- For `:root` types, a root must be resolvable or an error is raised.

For root consistency, the gem validates that these references do not conflict.

Example using all contextual references:

```ruby
RecordingStudioNotifications.notify(
  notification_type: :page_comment,
  recipient: user,
  actor: Current.actor,
  notifiable: page,
  recording: page_recording,
  root_recording: workspace_root,
  params: { page_title: page.title },
  url: "/pages/#{page.id}",
  idempotency_key: "comment-#{comment.id}-user-#{user.id}"
)
```

If your app does not use root scoping for a given type, prefer `scope: :global` or `scope: :optional_root` and omit root fields.

## 6. Create Notifications (Single Recipient)

### Minimal call

```ruby
RecordingStudioNotifications.notify(
  notification_type: :generic,
  recipient: user,
  params: { name: user.name }
)
```

### Production-grade call

```ruby
notification = RecordingStudioNotifications.notify(
  notification_type: :page_comment,
  recipient: recipient,
  actor: Current.actor,
  notifiable: page,
  recording: page_recording,
  root_recording: page_recording.root_recording,
  params: { page_title: page.title, comment_body: comment.body.to_s },
  url: Rails.application.routes.url_helpers.page_path(page),
  metadata: {
    comment_id: comment.id,
    page_id: page.id,
    workspace_id: page_recording.root_recording&.id
  },
  channels: [:in_app],
  idempotency_key: "comment-#{comment.id}-recipient-#{recipient.id}",
  deliver_later: true
)
```

### Arguments reference

- `notification_type:` required, must be registered
- `recipient:` required
- `title_key:` and `body_key:` are not accepted. They live on `register`. Passing either raises `ArgumentError`.
- `params:` required to match the names declared on the type. Keys are stored as strings. Do not pass HTML. An empty declared list means an empty hash.
- `url:` optional, sanitized for safety
- `metadata:` optional hash. After save, keys are strings. Read `notification.metadata["comment_id"]`, not a symbol key.
- `actor:` optional, falls back to configured resolver
- `notifiable:` optional polymorphic association
- `recording:` optional Recording Studio recording context
- `root_recording:` optional unless type scope requires it
- `channels:` optional requested channels
- `idempotency_key:` optional but strongly recommended for event-driven notifications
- `deliver_later:` optional per-call override
- `thread_key:` optional opaque string stored on the notification. A retry keeps the first value. This gem does not parse it.

## 7. Create Notifications For Multiple Recipients

`notify_each` is synchronous and returns one notification per recipient. Use it for a small list you already have in memory:

```ruby
notifications = RecordingStudioNotifications.notify_each(
  recipients: viewers,
  notification_type: :page_comment,
  actor: Current.actor,
  notifiable: page,
  recording: page_recording,
  root_recording: page_recording.root_recording,
  params: { page_title: page.title, comment_body: comment.body.to_s },
  url: Rails.application.routes.url_helpers.page_path(page)
)
```

For a large or dynamic audience, register a scope and call `notify_fan_out`. The call enqueues one job. The job receives GlobalIDs for the actor, recording, notifiable, and root recording, plus the scope name. It does not receive a relation.

```ruby
RecordingStudioNotifications.register_recipient_scope(:workspace_viewers) do |context|
  WorkspaceMembers.for_root(context.root_recording).where.not(id: context.actor.id)
end

RecordingStudioNotifications.notify_fan_out(
  recipient_scope: :workspace_viewers,
  notification_type: :page_comment,
  actor: comment.author,
  notifiable: page,
  recording: page_recording,
  root_recording: page_recording.root_recording,
  params: { page_title: page.title, comment_body: comment.body.to_s },
  url: Rails.application.routes.url_helpers.page_path(page),
  idempotency_key: "comment-#{comment.id}"
)
```

Sibling gems send staff alerts with `notify_admin`. The type must use `audience: :admin` and a root scope. The engine fans out to actors who can view the AdminRoot.

```ruby
RecordingStudioNotifications.notify_admin(
  notification_type: :app_error,
  actor: Current.actor,
  params: { message: error.message },
  idempotency_key: "app-error-#{error.id}"
)
```

When Accessible cannot resolve an AdminRoot, or the host sets `admin_root_resolver` to `nil`, `notify_admin` returns `nil` and writes nothing.

`idempotency_key` is required. One key covers the fan-out. The partial unique index on recipient plus key keeps the first row, including its `inbox` flag and channels. The job validates the type, title key, channels, URL, root, and `creation_action` once. It then inserts about 1,000 recipients per transaction: one preference query per chunk, cadence and time zone and `available_for?` per recipient, `insert_all` with `ON CONFLICT DO NOTHING`, and deliveries only for the ids that insert created. `inbox: false` skips `:in_app`. After the chunk commits, the job finds deliveries for this idempotency key and these recipients that are still pending and immediate, and enqueues those. A retry therefore sends deliveries that were committed before a crash and never enqueued. Deferred deliveries are not enqueued. The delivery job calls `adapter.deliver` once per delivery. Running it again skips a delivery that is already delivered, failed, or processing.

`before_service`, `around_service`, and `after_service` run on `RecordingStudio.configuration.hooks` once per inserted recipient inside the job. The service class is `RecordingStudioNotifications::Services::FanOut`. `notify.recording_studio_notifications` runs with them. A retry that inserts nothing does not run them again.

## 8. Trigger Notifications From Domain Events

Recommended pattern: trigger from a successful service/hook outcome, not directly in controllers.

```ruby
# Example pattern inside a hook or service callback
RecordingStudioNotifications.notify_fan_out(
  recipient_scope: :workspace_viewers,
  notification_type: :page_comment,
  actor: comment.author,
  recording: comment_recording,
  root_recording: comment_recording.root_recording,
  params: { page_title: page.title, comment_body: comment.body.to_s },
  url: Rails.application.routes.url_helpers.page_path(page),
  idempotency_key: "comment-#{comment.id}"
)
```

Benefits:

- Notifications only fire when the domain event truly succeeded.
- Clear retry semantics.
- Easier idempotency strategy.

## 9. Mark Notification As Read / Unread / Archive

### Via engine routes (recommended UI flow)

Mail and other off-site clients need an absolute URL. `RecordingStudioNotifications.notification_url(notification)` builds one from route `default_url_options` merged with the mailer options, dropping a blank mailer host or protocol so it cannot wipe the route value. `unsubscribe_url` still merges the mailer hash as stored. Set `config.action_mailer.default_url_options[:host]` and list that host in `config.allowed_url_hosts`. Mounted at `/notifications`, it looks like `https://example.com/notifications/notifications/ID/open`.

```erb
<%= link_to "Open", open_notification_path(notification), data: { turbo_method: :get } %>

<%= button_to "Mark read",
              mark_read_notification_path(notification),
              method: :patch %>

<%= button_to "Mark unread",
              mark_unread_notification_path(notification),
              method: :patch %>

<%= button_to "Archive",
              archive_notification_path(notification),
              method: :patch %>
```

Behavior:

- `open` marks unread notifications as read, then redirects to notification URL (or show page fallback).
- `mark_read` sets `read_at` once.
- `mark_unread` clears `read_at`.
- `archive` sets `archived_at` and removes from active list.

### Via model methods (service/admin use)

```ruby
notification.mark_read!
notification.mark_unread!
notification.archive!
notification.unarchive!
```

Scopes you can use in your own queries:

```ruby
RecordingStudioNotifications::Notification.for_recipient(user).unread
RecordingStudioNotifications::Notification.for_recipient(user).active
RecordingStudioNotifications::Notification.for_recipient(user).archived
```

## 10. Inbox And Menu Scoping

Inbox behavior:

- Back follows the previous page. Close goes home. Settings keeps an explicit back link to the inbox and has no close control. A notification and unsubscribe keep an explicit back link.
- Clear all and Settings are page nav actions. They stay in the top bar from 768px up and fold into that bar's menu on a smaller screen. Clear all is shown only while the inbox has something unread. It patches the inbox, and the response removes it from the bar and from the menu. Settings stays.
- The inbox index is current-root focused.
- Rootless/global notifications are included alongside the current root.
- When `admin_root_resolver` returns an AdminRoot, `current_root` inbox and bell queries also include rows on that AdminRoot. The viewer still needs Accessible `:view` on the AdminRoot.
- The index shows 25 groups per page, newest group first. It does not load every visible notice to build that page.
- The unread total is a `COUNT` of the whole visible inbox. It is not the number of rows on the page.
- A stored notification whose type is no longer registered stays in the database. The inbox, the bell, the unread count, and the JSON inbox leave that row out.

Menu behavior:

- The menu list loads the first time the bell opens. Until that response arrives, the dropdown shows a skeleton of notification rows. Endpoint (under mount path): `GET /notifications/menu.json?limit=5`. That response renders the dropdown HTML.
- Polling uses `GET /notifications/menu.json?count_only=1` and returns the unread count only. It does not render the dropdown. The bell adds `root_recording_id` from the page. A repeat poll sends `If-None-Match` and receives `304` when the unread state is unchanged.
- The menu response includes the unread count, recent items, and rendered menu HTML.
- A failed menu request shows "Couldn't load notifications" in the dropdown. Opening the bell again retries the request.
- The count uses `InboxScope.unread_count` when viewable roots are available in SQL. Otherwise it is `InboxScope.unread_total` after the per-row visible check.
- `limit` defaults to 5 and caps at 25. The unread count still covers notices that are not in that list.
- With rollup delivery off and root ids in SQL, the menu query is the newest rows up to `limit`. With rollup delivery on, a shown group includes every notice in that group.
- Without root ids in SQL, `visible_notification?` runs on each candidate before the list is cut.

Open behavior:

- `GET /notifications/:id/open` marks the row read and redirects to the stored URL, or to the show page when the URL is blank or unsafe.
- When `RecordingStudio::RootSwitchable` is loaded and the row has a `root_recording` other than the current selection, open calls `RecordingStudio::RootSwitchable.switch_root` with the current actor, device key, and `current_root_scope_key` (the host top-nav scope, not the inbox `inbox_scope` param). Then it redirects.
- A rootless row does not switch. A failed or refused switch still redirects. Hosts without Root Switchable are unchanged.

## 11. Channel Preferences

Settings lists the notification types a person can change, grouped by category. Each category is a card. On a wide screen the cards use the left two columns of a three-column grid and line up with the page title. Below that they are full width. The row text is the channels that are on, or None when every optional channel is off and none are required. When rollups are on and the type has a choice of frequency, or a required frequency, the row adds that frequency after a middle dot. A chevron at the end of the row opens that type in a dialog. The same form is a full page at `GET /settings/:type_key/edit`.

Optional channels are checkboxes. A required channel is checked, disabled, and explained under the box. Unchecking every optional channel saves each of them off. Frequency is a select when the person can change it, and a disabled select when the type requires one. Saving in the dialog closes it and updates the list. Saving on the full page returns to the list.

Reset to defaults stays in the top-right page nav. It asks for confirmation, then posts and deletes saved channel and cadence rows for every type on the list. Types hidden by `visible_to` keep their saved rows. Unknown, generic, and hidden types return 404 on the edit page.

Routes:

- `GET settings_path`
- `GET edit_notification_setting_path(type_key)`
- `PATCH notification_setting_path(type_key)`
- `POST reset_settings_path`

Preference model API:

```ruby
RecordingStudioNotifications::Preference.set!(
  recipient: user,
  notification_type: :page_comment,
  channel: :email,
  enabled: false
)

enabled = RecordingStudioNotifications::Preference.enabled_for?(
  recipient: user,
  notification_type: :page_comment,
  channel: :email,
  default: true
)

RecordingStudioNotifications::Preference.reset!(
  recipient: user,
  notification_types: [:page_comment]
)
```

Delivery selection rules:

- required channels always send
- optional channels send only if selected and not disabled by preference

`GET` / `PATCH notifications/preferences` on Recording Studio API wraps the same `Preference` methods for the current actor.

## 12. JSON API (Recording Studio API)

This gem depends on `recording_studio_api` `>= 1.1, < 2.0`. The engine registers inbox, member, and preference endpoints on every named API. When Recording Studio MCP is loaded, `McpCopy.register!` adds named tools that map to those endpoints on the public and operations surfaces (`list_notifications`, `show_notification`, `mark_notification_read`, `mark_notification_unread`, `archive_notification`, `unarchive_notification`, `list_notification_preferences`, `update_notification_preferences`). Types are `Notification` and `NotificationPreference`. This gem does not depend on `recording_studio_mcp`. Hosts include `McpCopy.tool_names[:public]` on the public MCP server and `[:operations]` on operations. Both lists are those eight names. Recording Studio MCP advertises `endpoint.name` on tools/list, so the three tools that hosts currently include show as `notifications_inbox`, `notifications_show`, and `notifications_mark_read`. `notify` / `notify_each` stay host emit.

`:id` on a member path is a notification row, not a recording. Those endpoints pass `scope_id: false`. API 1.1 still raises `ConfigurationError` at registration without `recordable_type:` or `scope_id: false`. Mark read, mark unread, archive, unarchive, and preference update declare `required_role: :view`. Those writes are the recipient's own inbox state, so a view-only key can call them. Index, show, and preference read stay on the GET default, which is view.

Handlers authorize with `access_grant.authorize!` on the token root, then the existing Accessible named actions. Inbox and member lookup use that token root plus rootless rows (global notifications, and optional-root notifications with no root). The inbox relation is `Notification.for_recipient(...).active.visible_in_inbox.in_inbox` with `inbox_scope: "current_root"`. Root view is `authorized_root_recording_ids(actor:, role: :view)` when `authorized_root_recording_ids_supported?` is true, and `visible_notification?` otherwise. Trashed roots are excluded in SQL. Pages use `page` and `per_page` with `LIMIT` and `OFFSET`. Member actions call `#mark_read!`, `#mark_unread!`, `#archive!`, and `#unarchive!`. `#unarchive!` accepts an archived inbox row. Show and the other member actions return not found for an archived row. HTML `clear_all` is not exposed over the API. It updates the visible unread rows in one statement, setting `cleared_at` and `updated_at`, and leaves `read_at` blank. Preference writes call `Preference.set!` / `set_cadence!` for the recipient. Leaving `enabled` out of a channel update does not call `Preference.set!`, so that channel row stays as it is. Preferences are not stored per root. List and update also return `notification_types` for types the recipient may manage. An unknown type or channel is rejected before write.

## 13. Add A Custom Channel Adapter

Register an adapter that responds to `deliver(notification:, delivery:)`.

```ruby
class EmailNotificationAdapter
  def deliver(notification:, delivery:)
    NotificationMailer.with(notification: notification).deliver_now
    delivery.mark_delivered!
  rescue StandardError
    delivery.mark_failed!
    raise
  end
end

RecordingStudioNotifications.register_channel(:email, EmailNotificationAdapter.new)
```

Then include `:email` in notification type `available_channels` (and optionally defaults).

## 14. Authorization Model

Three common checks exist:

- viewing notifications
- managing preferences
- optional creation authorization per notification type (`creation_action`)

If `RecordingStudioAccessible` is present, authorization uses its action checks. This gem requires Accessible `>= 0.44.0, < 1.0`. Roles are strings. Grant and bootstrap through `RecordingStudioAccessible.grant_access` and `bootstrap_owner_access!`, then migrate with `bin/rails generate recording_studio_accessible:migrations`. The inbox filters roots in SQL with `authorized_root_recording_ids(actor:, role: :view)`.

Without it, a safe fallback allows same actor == recipient access.

For root-scoped visibility, a notification can still be hidden if actor lacks view rights on that root. When the host has not defined Accessible `:view`, the engine supplies a default that calls `authorized?(actor:, recording:, role: :view)`.

## 15. Background Jobs And Delivery Pipeline

`notify` create flow:

1. validate input and authorization
2. create/find notification (idempotency)
3. create pending deliveries
4. enqueue `DeliveryJob` (or perform inline)

`DeliveryJob.perform(notification_id)` loads that notification's pending deliveries and calls `adapter.deliver` for each one that is not a deferred rollup. It claims the delivery by marking it processing first, so a second run skips a delivery that is already delivered, failed, or processing.

`notify_fan_out` create flow:

1. enqueue one `FanOutJob` with GlobalIDs and a recipient scope name
2. validate input and authorization once
3. insert notifications and deliveries in chunks of 1,000
4. after each chunk commits, enqueue one `FanOutDeliveryJob` for that chunk's pending immediate deliveries

`FanOutDeliveryJob` calls `adapter.deliver` once per delivery. The ids are the pending immediate deliveries for the chunk's recipients and idempotency key, not only the rows this attempt inserted. A second run skips deliveries that are delivered, failed, or processing. Deferred deliveries stay pending for `RollupDeliveryJob`. A chunk with only deferred channels enqueues nothing. Service hooks on `RecordingStudio.configuration.hooks` and `notify.recording_studio_notifications` still run only for rows this attempt inserted.

Important config options:

- `deliver_later` global default
- `queue_name` from `ApplicationJob`
- `raise_on_delivery_error` controls whether adapter errors bubble

## 16. Service hooks and instrumentation

`Notify` and `FanOut` call `RecordingStudio::Hooks` on `RecordingStudio.configuration.hooks`. Register there and filter by service class. `Notify` runs the hooks after validation and authorization. It returns `nil` before the hooks when no channel remains. `FanOut` runs them once per inserted recipient. `around_service` must call the block for other services. See [Service hooks](HOOKS.md).

```ruby
RecordingStudio.configuration.hooks.after_service do |service_class, notification|
  next unless service_class == RecordingStudioNotifications::Services::Notify

  Rails.logger.info("stored #{notification.id}")
end
```

Subscribe to these events:

- `notify.recording_studio_notifications`
- `deliver.recording_studio_notifications`

Example subscriber:

```ruby
ActiveSupport::Notifications.subscribe("notify.recording_studio_notifications") do |_name, start, finish, _id, payload|
  Rails.logger.info(
    "notification_created type=#{payload[:notification_type]} recipient=#{payload[:recipient].class}-#{payload[:recipient].id} duration_ms=#{((finish - start) * 1000).round}"
  )
end
```

## 16a. Accept an inbound reply

Use this when a channel receives a reply and the gem that owns the notification type should handle it. Email and Messages are channel and type owners. They are not dependencies of this gem.

1. Register the handler once. Re-registering the notification type does not remove it.

```ruby
RecordingStudioNotifications.register_reply_handler(:message_received) do |notification:, recipient:, body:, attachments:|
  filed = file_reply(notification:, recipient:, body:, attachments:)
  filed ? RecordingStudioNotifications::ReplyResult.ok : RecordingStudioNotifications::ReplyResult.rejected(:closed)
end
```

2. When you send, pass `thread_key:` if the owning gem needs to recognize the thread later. Read it from `notification.thread_key` inside the handler. `handle_reply` does not pass `thread_key` as its own argument. Read metadata with string keys. `notification.metadata["comment_id"]` is the stored value. `notification.metadata[:comment_id]` is nil, including for keys inside a nested hash.

3. In the channel gem, confirm the delivery id, then resolve it. A signed token is the usual check. `reply_target` does not authenticate the caller. Do not query `recording_studio_notifications_deliveries` yourself. Pass `channel:` when the reply arrived on a known channel. The lookup then matches that channel only.

```ruby
target = RecordingStudioNotifications.reply_target(delivery_id: delivery_id, channel: :email)
return if target.nil?

RecordingStudioNotifications.handle_reply(
  notification: target.notification,
  recipient: target.recipient,
  body: text,
  attachments: blobs,
  channel: :email,
  idempotency_key: message_id
)
```

`attachments` is an Array of `ActiveStorage::Blob`. Pass `[]` when there are none. The handler receives that array. This gem does not store the blobs.

`handle_reply` returns `ReplyResult` and does not raise for an expected outcome. Check `ok?`, `rejected?`, `duplicate?`, or `failed?`. `reason` is a symbol or nil.

The handler runs inside the claim transaction. Save the owning gem's rows there. Enqueue a job, broadcast, or call `notify` from `after_commit` on those rows. If the handler later raises, the claim rolls back. Work that already left the transaction is left behind.

The gem rejects `:recipient_mismatch` when the person is not the notification's recipient, `:not_visible` when that person cannot view the notification recording and cannot view the root, and `:not_replyable` when the type has no handler. Those three write no reply row. A replay returns `rejected` again, not `duplicate`. That is intended. A handler returns `ReplyResult.rejected(:your_reason)` for its own refusal. That row stays. A second call with the same channel and idempotency key returns duplicate and does not call the handler.

If the handler raises, the result is `failed(:handler_error)`. If it returns anything other than ok or rejected, the result is `failed(:invalid_result)`. Both roll back the claim, so a retry with the same key runs the handler again. The log line contains the exception class or the return value's class, not the reply text.

The unique index is `(channel, idempotency_key)`. Pick the key inside the channel, such as an email Message-ID. The same string on another channel is a separate reply.

The replies table stores the channel, the key, the status, and the reason. It does not store the body or the attachments. Pass Active Storage blobs through `attachments:` as you received them.

Subscribe to `reply.recording_studio_notifications` for `type`, `channel`, `outcome`, and `reason`. `Notify` and `FanOut` still use `RecordingStudio.configuration.hooks`. `handle_reply` does not run those hooks.

Run `bin/rails generate recording_studio_notifications:migrations` and `bin/rails db:migrate` on `0.20.0`. The new migration adds `thread_key` and `recording_studio_notifications_replies`.

## 17. Error Cases You Should Expect

Common `ArgumentError` causes:

- missing recipient
- blank title
- unregistered notification type
- required root not present for `:root` types
- unregistered or unavailable channel
- unsafe URL
- inconsistent root/recording/notifiable scope

An empty selected-channel list is not an error. `notify` returns `nil` and writes no notification.

Recommended handling pattern:

```ruby
begin
  RecordingStudioNotifications.notify(...)
rescue ArgumentError => e
  Rails.logger.warn("Notification skipped: #{e.message}")
end
```

## 18. Practical Implementation Checklist

1. Install gem, run install and migration generators, migrate.
2. Register all notification types in initializer.
3. Decide scope (`:global`, `:root`, `:optional_root`) per type.
4. Add event-driven notify calls with stable idempotency keys.
5. Ensure actor/root resolvers match your host app.
6. Wire UI actions to open/read/unread/archive routes.
7. Add optional channels and preferences only when you have adapters.
8. Add instrumentation subscribers for operational visibility.

## 19. Example: Full End-To-End Page Comment Flow

```ruby
# config/initializers/recording_studio_notifications.rb
RecordingStudioNotifications.configure do |config|
  config.actor_resolver = -> { Current.user }

  config.notification_types.register(
    :page_comment,
    label_key: "my_app.notifications.page_comment.label",
    description_key: "my_app.notifications.page_comment.description",
    default_channels: [:in_app],
    available_channels: [:in_app],
    title_key: "my_app.notifications.page_comment.title",
    body_key: "my_app.notifications.page_comment.body",
    trigger_key: "my_app.notifications.page_comment.trigger",
    params: %i[page_title comment_body],
    sample_params: { page_title: "Getting Started", comment_body: "Hi" },
    scope: :root
  )
end
```

```ruby
# app/services/comments/create_and_notify.rb
class Comments::CreateAndNotify
  def self.call(page:, author:, body:)
    comment = page.comments.create!(author: author, body: body)

    page_recording = RecordingStudio::Recording.find_by!(recordable: page)
    root = page_recording.root_recording

    RecordingStudioNotifications.notify_fan_out(
      recipient_scope: :workspace_viewers,
      notification_type: :page_comment,
      actor: author,
      notifiable: page,
      recording: page_recording,
      root_recording: root,
      params: { page_title: page.title, comment_body: body.to_s },
      url: Rails.application.routes.url_helpers.page_path(page),
      idempotency_key: "comment-#{comment.id}"
    )

    comment
  end
end
```

```erb
<!-- app/views/notifications/_item.html.erb -->
<%= link_to "Open", open_notification_path(notification) %>
<%= button_to "Mark read", mark_read_notification_path(notification), method: :patch %>
<%= button_to "Mark unread", mark_unread_notification_path(notification), method: :patch %>
<%= button_to "Archive", archive_notification_path(notification), method: :patch %>
<%= button_to "Unarchive", unarchive_notification_path(notification), method: :patch %>
```

This pattern gives you:

- dedupe-safe notification creation
- root-aware visibility
- standard read/unread/archive controls
- channel-delivery extensibility later

## 20. Final Notes

If you are just getting started, begin with:

- one type (`:generic` or one business type)
- one channel (`:in_app`)
- one event-driven creation path
- explicit idempotency key

Then incrementally add:

- additional types
- optional channels and preferences
- stricter creation authorization (`creation_action`)
- richer instrumentation and dashboards
