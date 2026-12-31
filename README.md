# RecordingStudioNotifications

RecordingStudioNotifications is a mountable Rails engine for root-aware, idempotent notifications in Recording Studio applications. Notifications use the engine's own tables; they are not Recording Studio recordings or recordables, and Recording Studio events remain separate.

## Features

- `RecordingStudioNotifications.notify`, `notify_each`, `notify_fan_out`, and `notify_admin` public APIs
- UUID notifications, deliveries, and per-recipient preferences
- Idempotent creation with a recipient-scoped `idempotency_key`
- Global, root-scoped, and optional-root notification types
- A pluggable channel registry with a bundled `:in_app` adapter
- Required and optional delivery channels, controlled by recipient preferences
- `inbox:` on a type or on `notify`, so a send can skip the inbox and its in-app delivery
- Public unsubscribe links (`unsubscribe_url`, `list_unsubscribe_headers`) and delivery email timestamps (`mark_email_*`)
- Optional per-type delivery cadences and grouped rollup delivery
- FlatPack/Tailwind inbox, notification menu, and preference UI
- Engine-owned Stimulus polling controller for the async notification menu
- Recording Studio Accessible authorization, ActiveSupport instrumentation, hooks, and install/migration generators
- Inbound replies. A channel gem resolves a delivery and hands the reply to the handler registered for that notification type
- Recording Studio API endpoints for the token root inbox (plus rootless rows), member actions, and preferences (`recording_studio_api` `>= 1.1, < 2.0`). When Recording Studio MCP is loaded, named tools map to those endpoints on the public and operations APIs

## Requirements

- Ruby 3.3 or newer
- Rails 8.1 (development and dummy locks: `8.1.4.1`)
- `recording_studio` `>= 7.1, < 8.0`, `recording_studio_accessible` `>= 0.44.0, < 1.0` (inbox, preferences, and `creation_action` pass `controller:` to `authorized_action?`), `flat_pack` `>= 0.2.33`, and `view_component` `>= 4.14, < 5`
- `recording_studio_metrics` `>= 0.9.0, < 1.0` for operations metrics registration
- `recording_studio_api` `>= 1.1, < 2.0` (API `v1.34.0` requires Recording Studio `>= 7.7.0`, Accessible `>= 0.50.0`, Logs `>= 0.8.0, < 2.0`, Moveable `>= 5.0, < 7.0`, Metrics `>= 0.9.0`, and Trashable `>= 0.17.0`)
- A host application with a current actor resolver and `config.authorize_write`; the bundled UI also expects FlatPack and Stimulus

Development and dummy Gemfiles pin Recording Studio to `~> 7.17` / `v7.17.0`, API to `~> 1.34` / `v1.34.0`, and Accessible to `~> 0.71` / `v0.71.0`. Hosts on API `>= 1.26` set `config.root_type` (for example `"Workspace"`) and drop `api_management_authorization_required`. Hosts MUST run the Recording Studio 7.4, 7.5, and 7.7 migrations (`add_recording_studio_recordings_root_type_creation_index`, `enforce_recording_studio_recording_root_invariant`, and `replace_recording_studio_recordings_root_index`) before writing with Recording Studio 7.7. The dummy app does not copy those migrations. From `0.11` onward access roles are strings with invitation plus dependent-grant columns; `0.12`–`0.15` move Accessible copy to Rails I18n (English shipped in the gem; rendered English unchanged). Accessible `0.14` adds optional action-audience tables; `0.17` filters kept rows through Trashable query helpers; `0.18` adds `ControllerAuth` for sibling engines. The dummy app copies those 0.8–0.14 migrations and grants seed access through `RecordingStudioAccessible.bootstrap_owner_access!` and `grant_access`. Hosts should run `bin/rails generate recording_studio_accessible:migrations` then `bin/rails db:migrate`; do not write `RecordingStudio::Access` rows directly.

Root and dummy Gemfiles pin Trashable `~> 1.4` / `v1.4.0` (`require: false`, query helpers only) next to Accessible. The dummy does not boot the Trashable engine, so it does not install the `purge_at` column. The dummy Gemfile also pins Admin to `~> 2.35` / `v2.35.0`, Orderable to `~> 0.13` / `v0.13.0`, and Metrics `~> 0.12` / `v0.12.0`. Both Gemfiles pin Flatpack to `~> 0.5` / `v0.5.42` and `view_component` `~> 4.19`. Icons are server-rendered. Hosts moving to Flatpack 0.2 remove the manual `flat_pack/heroicons` importmap pin and any `flat-pack--icon` controller registration. Inbox cards use `border: :strong`. `Card` no longer takes `style:`.

Hosts need Recording Studio `>= 7.1, < 8.0`, Flatpack `>= 0.2.33`, `view_component` `>= 4.14, < 5`, and Admin `>= 2.16.0` when they mount Admin. The gemspec requires Accessible `>= 0.44.0, < 1.0` and Metrics `>= 0.9.0, < 1.0`. Inbox root view uses `authorized_root_recording_ids(actor:, role: :view)`. `root_recording_for` only finds a root. Create one with `RecordingStudio.create_root_recording!(recordable, actor:)`. Set `config.authorize_write`. A new root is authorized with `root_recording` nil. A card that still passes `style:` drops that keyword and sets `border:` instead.

## Installation

Add the gem to the host application's `Gemfile`:

```ruby
gem "recording_studio_notifications"
gem "recording_studio", "~> 7.17", github: "bowerbird-app/RecordingStudio", tag: "v7.17.0"
gem "flat_pack", "~> 0.5", github: "bowerbird-app/flatpack", tag: "v0.5.42"
```

Install the engine, copy migrations, and migrate:

```bash
bundle install
bin/rails generate recording_studio_notifications:install
bin/rails generate recording_studio_notifications:migrations
bin/rails db:migrate
```

The installer mounts the engine at `/recording_studio_notifications` by default. Choose a different mount path when invoking it:

```bash
bin/rails generate recording_studio_notifications:install --mount-path=/notifications
```

The installer also adds Tailwind `@source` paths when it finds `app/assets/tailwind/application.css`, and adds the engine's polling controller to a standard Stimulus controller loader. Host apps should scan `app/{views,helpers}/**/*.{erb,rb}` on this gem (views and helpers). Class strings for the unread count badge and the individual unread dot live in helpers, so a views-only scan misses `text-white` and `bg-red-600`. Run `bin/rails tailwindcss:build` after adding those sources. Review the generated `config/initializers/recording_studio_notifications.rb`, register the notification types your app emits, and configure its actor/root resolvers.

## Configuration

Configuration can be set in the generated initializer, `config/recording_studio_notifications.yml`, or `Rails.application.config.x.recording_studio_notifications`.

```ruby
RecordingStudioNotifications.configure do |config|
  config.actor_resolver = -> { Current.actor }
  config.current_root_resolver = ->(controller:) { controller.send(:current_root_recording) }
  # config.admin_root_resolver = -> { RecordingStudioAccessible.admin_root }
  config.allowed_url_hosts = ["example.com"]
  config.default_channels = [:in_app]
  # config.auto_default_channels = [:push]
  # config.default_channel_overrides = { page_comment: [:in_app, :email] }
  config.deliver_later = true
  config.queue_name = :default
  config.raise_on_delivery_error = false
  config.polling_interval_seconds = 60

  config.notification_types.register(
    :page_comment,
    label_key: "my_app.notifications.page_comment.label",
    category: :collaboration,
    description_key: "my_app.notifications.page_comment.description",
    title_key: "my_app.notifications.page_comment.title",
    body_key: "my_app.notifications.page_comment.body",
    trigger_key: "my_app.notifications.page_comment.trigger",
    params: %i[name page comment],
    sample_params: { name: "Ada", page: "Getting Started", comment: "Can we add a screenshot?" },
    icon: :chat_bubble_left_ellipsis,
    default_channels: [:in_app],
    required_channels: [],
    available_channels: [:in_app, :email],
    scope: :root,
    creation_action: :create_page_comment_notification
  )
end
```

`config.default_channels` is the fallback when a type omits `default_channels`. It does not replace a type that already set its own defaults. `config.auto_default_channels` adds a registered channel to every type that lists it in `available_channels`. `config.default_channel_overrides` replaces one type's defaults and still keeps `required_channels`. Saved preferences win over both. Optional channels that are not registered yet are skipped; a missing required channel still raises.

The engine registers a default `:generic` type with `:in_app` delivery. `allowed_url_hosts` controls absolute HTTP(S) notification URLs; relative paths are always accepted. A non-blank URL that contains a backslash, an ASCII or C1 control (`\x00`–`\x1F`, `\x7F`, `U+0080`–`U+009F`), or `U+2028` / `U+2029` is rejected. Percent-encoded controls in the path, query, or fragment (`%0A`, `%00`) are rejected. `%5C` stays allowed. Examples: `"/a\nb"`, `"/\\evil"`, `"\x00"`, `"/a\tb"`, and `"/a%0Ab"`.

`config.admin_root_resolver` returns the AdminRoot recording. By default it calls `RecordingStudioAccessible.admin_root` when Accessible is loaded. Override it only when notifications should use a different recording. Set it to `nil`, or a proc that returns `nil`, to hide `:admin` types and make `notify_admin` a no-op. `configuration.resolve_admin_root` calls the resolver and returns `nil` when the result is blank.

`config.default_inbox_scope` is `"current_root"` or `"all"`. It defaults to `"current_root"`, which keeps the inbox, bell menu, and group pages on the current root plus rootless rows. When `admin_root_resolver` returns an AdminRoot, those `current_root` queries also include rows on that AdminRoot. Accessible `:view` on the AdminRoot still hides the row after a grant is revoked. `"all"` lists every root. A request may pass `inbox_scope=all` or `inbox_scope=current_root`. Any other value falls back to the config. `inbox_scope=all` still hides a row the viewer cannot see. When Accessible implements `authorized_root_recording_ids`, that check is one SQL predicate: a rootless row stays, and a rooted row stays only when `authorized_root_recording_ids(actor:, role: :view)` includes that root. A trashed root is left out in SQL. Older Accessible keeps `visible_notification?`, one row at a time, and applies that check before it keeps a page. The unread total is a `COUNT` of every visible row, including rows the current page does not show. The bell shell renders that count in the page HTML when Accessible can list viewable roots in SQL. Without that list, the shell leaves the badge empty and the poll fills it. A `COUNT` on that path would include roots the viewer cannot see. The menu loads the newest groups up to its limit (5 by default, 25 at most). The inbox index loads 25 groups per page. A rollup group's next page loads 20 notices. When root ids are available in SQL and rollup delivery is off, each group is one row, so those queries use `ORDER BY` with `LIMIT` and, on the index and the group page, `OFFSET`. When rollup delivery is on, a group on the page still includes every notice in that group. Clear all updates those visible unread rows in one statement and leaves `read_at` blank. The root-switch dropdown still uses its own scope param.

Opening a notification (`GET .../notifications/:id/open`) marks it read and redirects. When Root Switchable is loaded and the row belongs to a different root than the current selection, open writes that root onto the current Root Switchable selection (actor, device, and the host top-nav scope key) before the redirect. A rootless row does not switch. A refused or missing switcher still redirects.

### Layout

`config.layout` chooses the shell for inbox, settings, notification, and unsubscribe. It defaults to `nil`. `"recording_studio/default_layout"` does not set `lang` or `dir`. A host layout that calls `recording_studio_locale_attributes` still does.

```ruby
config.layout = nil
config.layout = "application"
config.layout = false
config.layout = ->(controller:) { "recording_studio/default_layout" }
```

`nil` uses `RecordingStudio.configuration.layout`, then `"recording_studio/default_layout"`. `false` renders no layout. A callable is invoked as `call(controller:)` and must return a String, `nil`, or `false`. Anything else raises `ArgumentError` when assigned.

The default template draws one page title from `content_for :title` and `content_for :subtitle`. Back and close come from `flat_pack_page_nav`. On the inbox, back follows the previous page and there is no close (×) control. Settings keeps an explicit back link to the inbox and has no close control, even when `return_to` is in the query string. A notification and unsubscribe keep an explicit back link to the screen that opened them. Close on those screens still goes home. Page actions come from `register_page_nav`. The layout draws them in one button group that stays a row from 768px up and collapses into a menu below that. Inbox Clear all and Settings use that group. Settings Reset to defaults uses it too, as a confirmed POST. Clear all is there only while something is unread, and a successful clear removes it. Do not render a second `FlatPack::PageTitle` in the view body.

### Notification types

Each type has a `label`, optional `description`, `category`, optional `audience`, Heroicons v2 `icon`, channels, scope, optional `creation_action`, optional `visible_to`, and optional `channel_options`. `audience` is `:user` (the default) or `:admin`. Settings tags `:admin` types with an Admin badge. The Admin catalog lists the audience. An `:admin` type appears on settings only when the recipient has Accessible `:view` on the resolved AdminRoot. `visible_to:` can narrow that further. A `:user` type still uses `visible_to:` alone. Valid scopes are:

- `:global`: always rootless.
- `:root`: requires a root recording.
- `:optional_root`: may be root-scoped or rootless.

Types can also offer delivery cadences. Valid values are `:individual`, `:daily`, `:every_other_day`, `:weekly`, `:biweekly`, and `:monthly`.

```ruby
config.notification_types.register(
  :weekly_digest,
  label_key: "my_app.notifications.weekly_digest.label",
  title_key: "my_app.notifications.weekly_digest.title",
  body_key: "my_app.notifications.weekly_digest.body",
  trigger_key: "my_app.notifications.weekly_digest.trigger",
  params: [],
  default_channels: [:in_app, :email],
  available_channels: [:in_app, :email],
  allowed_cadences: [:individual, :daily, :weekly],
  default_cadence: :weekly,
  scope: :optional_root
)
```

`audience:` is optional and defaults to `:user`. Pass `:admin` for staff kinds so settings and the Admin catalog can tell them apart from ordinary types. `category:` stays free for topic grouping. An unknown audience raises `ArgumentError`. `notification_types.for_audience(:admin)` returns the matching types sorted by key.

`visible_to:` is an optional proc. It receives the settings recipient. For a `:user` type, `nil` (the default) shows the type to everyone who can open settings. For an `:admin` type, settings and preference writes fail closed unless `resolve_admin_root` returns a recording and `RecordingStudioAccessible.authorized?(actor:, recording:, role: :view)` is true. If the type also sets `visible_to:`, both checks must pass. Delivery still uses every registered type.

```ruby
config.notification_types.register(
  :app_error,
  label_key: "my_app.notifications.app_error.label",
  title_key: "my_app.notifications.app_error.title",
  body_key: "my_app.notifications.app_error.body",
  trigger_key: "my_app.notifications.app_error.trigger",
  params: [],
  default_channels: [:email],
  available_channels: [:email],
  required_channels: [],
  allowed_cadences: [:individual, :daily],
  default_cadence: :daily,
  audience: :admin,
  scope: :root
)
```

`channel_options:` stores per-channel settings on the type. Keys are symbols, the hashes are frozen, and leaving it out stores `{}`. Each key must be one of that type's `available_channels`. A typo such as `:emial` raises `ArgumentError`. Unknown top-level keys still raise `ArgumentError`.

```ruby
config.notification_types.register(
  :page_comment,
  label_key: "my_app.notifications.page_comment.label",
  title_key: "my_app.notifications.page_comment.title",
  body_key: "my_app.notifications.page_comment.body",
  trigger_key: "my_app.notifications.page_comment.trigger",
  params: %i[name page comment],
  sample_params: { name: "Ada", page: "Getting Started", comment: "Hi" },
  default_channels: [:in_app, :email],
  available_channels: [:in_app, :email],
  channel_options: {
    email: {
      individual_mailer: "PageCommentMailer",
      rollup_mailer: "PageCommentRollupMailer"
    }
  }
)
# type.channel_options.dig(:email, :individual_mailer)
```

`title_key`, `body_key`, `trigger_key`, and `params` are required. `params` may be an empty array. `sample_params` must include every declared param, and the registry freezes a copy. A key that is not a full I18n key raises `ArgumentError`. `notify` does not take `title_key` or `body_key`. It copies those keys from the type and checks the call's `params` against the declared list. A missing or unknown param raises `ArgumentError`.

```ruby
config.notification_types.register(
  :page_comment,
  label_key: "my_app.notifications.page_comment.label",
  title_key: "my_app.notifications.page_comment.title",
  body_key: "my_app.notifications.page_comment.body",
  trigger_key: "my_app.notifications.page_comment.trigger",
  params: %i[name page],
  sample_params: { name: "Ada", page: "Getting Started" }
)
```

When Recording Studio Admin is loaded, All notifications links to Notification catalog. The table lists every registered type. Title, body, and the trigger render from the registration and `sample_params` in the language selected on the screen. A key missing in that language shows "Missing translation" on the row. The screen is read-only. See [Migration from 0.24 to 0.25](docs/recording_studio_notifications/CONFIGURATION.md#migration-from-024-to-025).

A type with `required_channels: []` can be saved with no channel. Settings shows a None option. `notify` then creates nothing and raises nothing. Recipients who pick channels still get those deliveries.

Cadence preferences and rollup delivery are disabled by default. Enable them only after registering rollup-capable external channel adapters:

```ruby
config.rollup_delivery_enabled = true
config.rollup_reservation_timeout = 15.minutes
```

## Creating notifications

```ruby
notification = RecordingStudioNotifications.notify(
  notification_type: :page_comment,
  recipient: user,
  actor: Current.actor,
  notifiable: page,
  root_recording: current_root_recording,
  params: { name: "Ada", page: page.title, comment: comment.body },
  url: "/pages/#{page.id}",
  metadata: { comment_id: comment.id },
  idempotency_key: "comments/#{comment.id}/recipient/#{user.id}",
  deliver_later: true
)
```

`recipient` and `notification_type` are required. `params` must match the names declared on the type. The notification type determines whether a root recording is required. `actor` defaults to `config.actor_resolver`; a root can also be derived from `recording:` or `notifiable:` when they belong to a Recording Studio root.

Send the same payload to several recipients with `notify_each`:

```ruby
RecordingStudioNotifications.notify_each(
  recipients: users,
  notification_type: :page_comment,
  params: { name: "Ada", page: "Notes", comment: "Hi" },
  url: "/"
)
```

`notify_each` stays synchronous and returns one row per recipient. For a large audience, register a recipient scope and enqueue one fan-out job. The job receives GlobalIDs and the scope name. It does not receive a relation.

The engine registers `:admin_root`. That scope lists distinct actors with Accessible `:view` or stronger on `context.root_recording`, or on `resolve_admin_root` when the context root is blank. `notify_admin` uses that scope:

```ruby
RecordingStudioNotifications.notify_admin(
  notification_type: :app_error,
  idempotency_key: "app-error-#{error.id}",
  params: {}
)
```

`notification_type` must be registered with `audience: :admin`. Otherwise the call raises `ArgumentError`. When `resolve_admin_root` is `nil`, `notify_admin` returns `nil` and enqueues nothing. Sibling gems can call it on hosts that have no AdminRoot. When the AdminRoot is present, the call delegates to `notify_fan_out` with `recipient_scope: :admin_root` and `root_recording` set to that AdminRoot.

```ruby
RecordingStudioNotifications.register_recipient_scope(:all_users) { User.all }

RecordingStudioNotifications.notify_fan_out(
  recipient_scope: :all_users,
  notification_type: :system_announcement,
  actor: Current.actor,
  params: { name: "Ada", time: "22:00" },
  idempotency_key: "maintenance-2026-11-14"
)
```

`idempotency_key` is required. The same key covers every recipient. The partial unique index on `(recipient_type, recipient_id, idempotency_key)` keeps the first write, including `inbox`. The job checks the type, title, channels, URL, root, and `creation_action` once, then inserts about 1,000 recipients per transaction. Each chunk loads preferences once. Cadence, time zone, and `available_for?` are applied per recipient. `inbox: false` skips `:in_app`. After the chunk commits, the job enqueues every still-pending immediate delivery for that idempotency key and those recipients. A crash between commit and enqueue is recovered on retry. Deferred deliveries are not enqueued. The delivery job calls `adapter.deliver` once per delivery and skips one that is already delivered, failed, or processing. Service hooks and `notify.recording_studio_notifications` run only for rows this attempt inserted. `notify` stays synchronous. `DeliveryJob.perform(notification_id)` stays the single-notification job.

Pass `channels:` to request a subset of a type's available channels. Required channels are always included. Optional channels respect each recipient's preference.

Pass `inbox: false` to keep the notification and its email (and any other non-in-app) deliveries without listing it in the inbox, menu, unread count, or clear-all. The type can default `inbox:` too. A per-call value wins. `inbox: false` does not create an `:in_app` delivery, and it raises `ArgumentError` when `:in_app` is required. The default is `true`, so existing rows stay in the inbox. A retry with the same `idempotency_key` keeps the first `inbox` flag and the first set of channels. `open` still marks a hidden notification read and redirects. `show`, mark read, mark unread, archive, and unarchive return 404.

Pass `thread_key:` on `notify` or `notify_fan_out` when the sender needs an opaque thread id on the notification. The string is stored as given, after stripping blank space. This gem does not parse it. A retry with the same `idempotency_key` keeps the first `thread_key`.

## Inbound replies

A channel gem can hand a recipient's reply to the gem that owns the notification type. This gem does not depend on email or on Messages. It does not read or store the reply text. `notifications_email` (Action Mailbox) and Messages will call this API. They are not required to install notifications.

The reply handler is a separate registry from notification types. Hosts re-register types in `to_prepare`. That does not remove the handler. Registering a handler again for the same type replaces it. `replyable?(type)` is true only when a handler is registered.

```ruby
RecordingStudioNotifications.register_reply_handler(:message_received) do |notification:, recipient:, body:, attachments:|
  filed = file_reply(notification:, recipient:, body:, attachments:)
  filed ? RecordingStudioNotifications::ReplyResult.ok : RecordingStudioNotifications::ReplyResult.rejected(:closed)
end
```

Return `ReplyResult.ok` or `ReplyResult.rejected(:reason)`. A reason is a symbol. Do not put an address or other personal data in it. `handle_reply` does not take `thread_key` and does not pass it as a handler argument. Read `notification.thread_key` when the owning gem needs the id it stored at send time.

`notification.metadata` keys are strings after the row is saved. A symbol key passed to `notify` is stored under that string. Read `notification.metadata["comment_id"]`. `notification.metadata[:comment_id]` is nil. Nested hash keys are strings too.

`attachments` is an Array of `ActiveStorage::Blob`. The array may be empty. The handler receives that array as given. This gem does not store it.

The handler runs inside the claim transaction. Save the reply's own records there. Enqueue a job, broadcast, or call `notify` from an `after_commit` callback on those records. A rollback removes the claim and the records saved in the transaction. It does not cancel a job or broadcast that already left the transaction.

A channel gem resolves the delivery, then submits the reply. It does not query these tables. Confirm the delivery id before calling `reply_target`. A signed token is the usual check. `reply_target` only loads the row.

```ruby
target = RecordingStudioNotifications.reply_target(delivery_id: delivery_id, channel: :email)
return if target.nil?

result = RecordingStudioNotifications.handle_reply(
  notification: target.notification,
  recipient: target.recipient,
  body: text,
  attachments: blobs,
  channel: :email,
  idempotency_key: message_id
)
```

`reply_target` returns a `ReplyTarget` with `notification` and `recipient`, or nil when the id is missing or not a delivery id. Pass `channel:` to require that channel. `:email` and `"email"` match the same row. A different channel returns nil. Omit `channel:` to match the id on any channel. `handle_reply` returns a `ReplyResult` and does not raise for an expected outcome.

| Result | Meaning |
| --- | --- |
| `ok` | The handler returned `ReplyResult.ok`. |
| `rejected(:reason)` | The recipient does not match, the recipient can no longer see the notification, the type has no handler, or the handler returned `ReplyResult.rejected`. |
| `duplicate` | This channel and idempotency key were already claimed. The handler is not called again. |
| `failed(:handler_error)` | The handler raised. The claim is rolled back, so the same key can be retried. |
| `failed(:invalid_result)` | The handler returned something other than ok or rejected. The claim is rolled back. |

The claim and the handler run in one transaction. The unique key is `(channel, idempotency_key)`. A key is unique inside one channel, so the same string on another channel is a different reply. The reply row stores the channel, the key, the status (`ok` or `rejected`), and the reason. It does not store the body or the attachments. Attachments are passed through to the handler as given.

Rejected reasons from this gem are `:recipient_mismatch`, `:not_visible`, and `:not_replyable`. `:not_visible` on a reply means the recipient cannot view the notification recording and cannot view the root. The inbox still checks the root. The actor is the recipient. Those three are decided before a reply row is written, so they are not stored. A replay of the same key returns `rejected` again, not `duplicate`. That is intended. A handler's own `ReplyResult.rejected` is stored, and a replay of that key returns `duplicate`.

`Notify` and `FanOut` still run `RecordingStudio.configuration.hooks`. `handle_reply` does not. Subscribe to `reply.recording_studio_notifications` for `type`, `channel`, `outcome`, and `reason`. The event does not include the body.

## Open link

```ruby
RecordingStudioNotifications.notification_url(notification)
# "https://example.com/notifications/notifications/ID/open" when mounted at /notifications
```

The link is absolute. Set `config.action_mailer.default_url_options[:host]` first. A blank mailer host or protocol does not replace `routes.default_url_options`. `unsubscribe_url` still merges the mailer hash as stored. If neither host is set, `notification_url` raises `ArgumentError`. Add that host to `config.allowed_url_hosts`, or `UrlSafety` rejects the link. The path is the engine open route under the mount.

## Unsubscribe

```ruby
url = RecordingStudioNotifications.unsubscribe_url(
  recipient: user,
  notification_type: :page_comment,
  channel: :email
)
headers = RecordingStudioNotifications.list_unsubscribe_headers(
  recipient: user,
  notification_type: :page_comment,
  channel: :email
)
# { "List-Unsubscribe" => "<https://...>", "List-Unsubscribe-Post" => "List-Unsubscribe=One-Click" }
```

The link is a signed GlobalID. Its purpose is that notification type and channel, so one link cannot change another type or channel. It expires after `config.unsubscribe_expires_in` (default 1 year). GET shows a confirmation page and writes nothing. The form POST turns that optional channel off, then redirects to the done page. A POST whose body is `List-Unsubscribe=One-Click` turns it off and returns 200. Required channels stay on. Set the host `default_url_options` (the same host mailers use) so the URL is absolute.

`Delivery#mark_email_unsubscribed!(at:)` stores `email_unsubscribed_at` and turns that type's email preference off. `mark_email_bounced!`, `mark_email_opened!`, `mark_email_clicked!`, and `mark_email_complained!` store their own timestamps. A bounce does not mark the delivery failed.

`Delivery#email_event_applied?(type)` is true once that timestamp is stored. `email_event_at(type)` returns the time in `Time.zone`, or `nil` when the timestamp is missing or not a valid ISO 8601 time. `type` is `opened`, `clicked`, `bounced`, `complained`, or `unsubscribed`. Anything else raises `ArgumentError`. A valid stored time stays put. An unparseable value is replaced the next time that event is marked.

## Host UI integration

The engine supplies an inbox, preferences screen, and async top-nav notification menu. Add the menu helper to a host layout:

```ruby
# app/helpers/application_helper.rb
module ApplicationHelper
  include RecordingStudioNotifications::MenuHelper
end
```

```erb
<%= recording_studio_notifications_async_menu(recipient: current_user, limit: 5) %>
```

The helper renders FlatPack's `Notification::Component` with the viewer's unread count in the badge. The bell opens on a skeleton of notification rows. The first open requests the menu. Later opens reuse that list, and the next open requests it again when the unread count has changed. The response replaces the skeleton with the list, or with the empty message when there are no items. A failed request shows "Couldn't load notifications", and the next open tries again. Polling fetches the unread count only, at `config.polling_interval_seconds` (60 seconds by default), and does not load the menu. The count uses `config.default_inbox_scope` (default `current_root`) for the signed-in viewer. When Accessible can list viewable roots in SQL, the badge is `InboxScope.unread_count` in the page HTML. Otherwise the badge stays empty until one count request, so the shell does not count a root the viewer cannot see. That request and the poll use the same access check as the menu: `InboxScope.unread_count` on the SQL path, and `InboxScope.unread_total` after the per-row visible check otherwise. The helper returns nothing for a blank recipient.

The polling controller is `recording-studio-notifications--notification-polling`. `lazyLoadControllersFrom("controllers", application)` loads it. Do not add `lazyLoadControllersFrom("controllers/recording_studio_notifications", application)`. That second root requests `controllers/recording_studio_notifications/recording_studio_notifications/...`, and the import fails.

While the bell is open, the menu panel is appended to `document.body`. Flatpack then positions that panel with viewport coordinates. A top bar with `backdrop-filter` would otherwise be the containing block for `position: fixed` and shift the panel by the bar's offset.

The host layout must include its normal `javascript_importmap_tags` and a Stimulus application. The engine registers its importmap pins and JavaScript asset path automatically.

## Internationalization

The engine ships English defaults in `config/locales/en.yml` under `recording_studio.notifications.*`. Rails engines load `config/locales` automatically; this gem does not append to `I18n.load_path` in an initializer (that would re-add English after the host and wipe host overrides). Menu chrome, inbox, settings, flashes, channel and cadence labels, category names, the notification show subtitle, compact date formats, badge overflow, and Admin chrome other than table column headers resolve those keys at request time. Admin column headers stay literal English.

Inbox counts (`inbox.count`, `inbox.unread`, `inbox.unread_aria`) use `one` and `other`. `inbox.heading` interpolates those phrases. Compact dates read `formats.compact_day` (`%b %-d`), `formats.compact_month` (`%b %Y`), and `formats.compact_day_with_year` (`%b %-d, %Y`). Override those strings to change the order. The show subtitle is `NotificationType#localized_label`, the `label_key` registered on the type, translated in the viewer's locale. The built-in generic type uses `categories.system`, `types.generic.label`, and `types.generic.description`. Unknown keys fall back to the default locale, then to `missing.text`.

Other languages are the host's job. Copy the same keys into `config/locales/<locale>.yml` and list that locale in `config.i18n.available_locales`. A host key with the same name overrides the English default. The dummy app's `test/dummy/config/locales/fr.yml` is a complete French override you can copy.

`RecordingStudio_Internationalization` is optional and a host dependency. This gem does not declare it. Hosts that want a language selector add that gem themselves.

A notification stores `title_key`, `body_key`, and `params`. The inbox, the menu, and the notification page translate those keys in the viewer's locale. Accessible action labels stay English at registration. A host translates a type by putting strings under the `label_key` it registered.

Menu arguments that already accept custom text (`bell_label`, `empty_text`) still override the locale default, including `nil`.

## Channels, preferences, and delivery

The bundled `:in_app` adapter marks deliveries as delivered. Register an external adapter with:

```ruby
RecordingStudioNotifications.register_channel(:email, MyEmailAdapter.new)
```

Every adapter must implement `deliver(notification:, delivery:)`. Render title and body inside the recipient's locale. `with_recipient_locale` uses `recipient.locale` when that value is an available locale, and `I18n.default_locale` otherwise.

```ruby
def deliver(notification:, delivery:)
  RecordingStudioNotifications.with_recipient_locale(notification.recipient) do
    title = notification.title
    body = notification.body
    # send title and body
  end
  delivery.mark_delivered!
end
```

Adapters may optionally implement:

```ruby
available_for?(recipient:, notification: nil, delivery: nil)
```

Optional channels are skipped when `available_for?` returns false. Required channels that are not available raise an error.

Sensitive content such as OTP codes must not be stored in persisted `params` or `metadata`. Register a delivery payload resolver per notification type and call `delivery_payload_for` at send time. The fallback payload renders `title` and `body` in the recipient's locale:

```ruby
RecordingStudioNotifications.register_delivery_payload_resolver(:otp_sign_in) do |notification:, delivery:|
  { title: "Your sign-in code", body: generate_otp_for(notification.recipient), url: nil }
end

payload = RecordingStudioNotifications.delivery_payload_for(notification: notification, delivery: delivery)
```

Types without a resolver use the rendered `title`, `body`, and stored `url`.

When `rollup_delivery_enabled` is true, adapters used with a non-individual cadence must additionally implement:

```ruby
deliver_rollup(
  notifications:, deliveries:, rollup_key:, cadence:,
  period_starts_at:, period_ends_at:, idempotency_key:
)
```

The preferences list groups notification types by category. Each type has its own edit page for optional channels and, when rollups are enabled, cadence. Required channels stay on. Schedule closed rollups with:

```bash
bin/rails recording_studio_notifications:deliver_rollups
```

Delivery failures mark the delivery failed. Set `config.raise_on_delivery_error = true` when your job backend should retry by raising the original error.

## Routes and authorization

All paths below are relative to the engine mount point:

- `/` and `/notifications`: current-root inbox, including global/rootless notifications
- `/notifications/menu.json`: async notification-menu payload
- `/notifications/:id/open`: marks a notification read and redirects to its URL
- `/notifications/:id/mark_read`, `/mark_unread`, `/archive`, and `/unarchive`: inbox actions
- `/notifications/clear_all`: clears visible unread notifications
- `/settings`: notification preferences, grouped by category in cards. On a wide screen the cards use the left two columns of a three-column grid. Below that they are full width. Each row opens that type in a dialog. `/settings/:type_key/edit` is the same form as a full page. `POST /settings/reset` restores the types on that list.

The engine resolves the current recipient from `current_user`, when available, then `config.actor_resolver`. It registers Accessible actions for viewing notifications and managing preferences when `RecordingStudioAccessible` is present. It also registers a default `:view` action that calls `RecordingStudioAccessible.authorized?(actor:, recording:, role: :view)` when the host has not defined `:view`. Root-scoped visibility uses that action on the root recording. A type's `creation_action:` is checked before it can be emitted.

## Hooks and instrumentation

`Notify` and `FanOut` run `before_service`, `around_service`, and `after_service` on `RecordingStudio.configuration.hooks`. Filter by `RecordingStudioNotifications::Services::Notify` or `RecordingStudioNotifications::Services::FanOut`. `around_service` receives the service instance. Call the block for every other service. Details are in [Service hooks](docs/recording_studio_notifications/HOOKS.md).

```ruby
RecordingStudio.configuration.hooks.after_service do |service_class, notification|
  next unless service_class == RecordingStudioNotifications::Services::Notify

  Rails.logger.info("Created #{notification.id}")
end
```

Subscribe to these ActiveSupport notifications:

- `notify.recording_studio_notifications`
- `deliver.recording_studio_notifications`
- `deliver_rollup.recording_studio_notifications`
- `reply.recording_studio_notifications` (`type`, `channel`, `outcome`, `reason`)

## Cloud Agent boot

Cloud Agent Builds run `.cursor/install.sh`, then `.cursor/fetch-skills.sh`.
The install hook provisions a cold image. On a warm snapshot it skips apt,
ruby-build, db:prepare, and tailwind when Ruby, bundle, and Postgres are
already usable. If `RAILS_MASTER_KEY` is set, `install.sh` writes gitignored
`test/dummy/config/master.key` so dummy credentials decrypt. Fetch-skills
always runs last. `.cursor/start.sh` starts PostgreSQL on each boot. Rebuild
with Draft off to load a new pack. See
[Cursor skills in Cloud Agents](docs/cursor-skills.md).

Dummy credentials (`test/dummy/config/credentials.yml.enc`) are encrypted with
the shared RecordingStudio_* development master key. Set `RAILS_MASTER_KEY` or
put that key in `test/dummy/config/master.key` (gitignored). Keep the encrypted
file; do not generate a per-repo dummy key.

## Validation

Run both suites from the repository root. `rake test:all` runs the gem suite, the dummy app suite, and prints one SimpleCov result for `app/` and `lib/`. That result counts lines Ruby can execute. A gem-only report is lower: `track_files` also counts lines such as `end` on files that suite never loads, and collation drops those once the dummy suite loads the file. The dummy suite includes system tests that drive the settings page in headless Chrome. Session reset clears storage for the Capybara server origin. Chrome 158 and later reject a `*` origin.

```bash
bundle exec rake test:all
```
# RecordingStudioNotifications

RecordingStudioNotifications is a Recording Studio addon Rails engine for root-aware, idempotent notifications.

## Features

- `RecordingStudioNotifications.notify`, `notify_each`, `notify_fan_out`, and `notify_admin` public APIs
- Notification type registry with `default_channels`, `required_channels`, `available_channels`, `scope`, optional `creation_action`, optional `visible_to`, and optional `inbox`
- Public unsubscribe links and `list_unsubscribe_headers`
- `Delivery#mark_email_unsubscribed!`, `mark_email_bounced!`, `mark_email_opened!`, `mark_email_clicked!`, and `mark_email_complained!`
- Pluggable channel registry with bundled `:in_app` adapter
- UUID notifications, deliveries, and preferences tables
- Nullable `root_recording_id` for global/rootless notifications
- Current-root inbox behavior that includes global/rootless notifications
- Per-recipient settings for optional channels; required channels ignore preferences
- Accessible integration for root visibility, preference management, and optional creation authorization
- ActiveSupport instrumentation for notification creation and delivery
- FlatPack/Tailwind inbox and settings UI
- FlatPack notification menu integration with async hydration and configurable polling
- Install and migrations generators

Notifications are stored in their own engine tables and are not RecordingStudio recordings or recordables; Recording Studio events remain separate.

## Installation

Add the gem and install it in your host app:

```ruby
gem "recording_studio_notifications"
gem "recording_studio", "~> 7.17", github: "bowerbird-app/RecordingStudio", tag: "v7.17.0"
gem "flat_pack", "~> 0.5", github: "bowerbird-app/flatpack", tag: "v0.5.42"
```

```bash
bin/rails generate recording_studio_notifications:install
bin/rails generate recording_studio_notifications:migrations
bin/rails db:migrate
```

Mount the engine in your app routes:

```ruby
mount RecordingStudioNotifications::Engine, at: "/notifications"
```

## Configuration

```ruby
RecordingStudioNotifications.configure do |config|
  config.actor_resolver = -> { Current.actor }
  config.current_root_resolver = ->(controller:) { controller.send(:current_root_recording) }
  # config.admin_root_resolver = -> { RecordingStudioAccessible.admin_root }
  config.allowed_url_hosts = ["example.com"]
  config.default_channels = [:in_app]
  config.auto_default_channels = []
  config.default_channel_overrides = {}
  config.polling_interval_seconds = 60

  config.notification_types.register(
    :page_comment,
    label_key: "my_app.notifications.page_comment.label",
    description_key: "my_app.notifications.page_comment.description",
    title_key: "my_app.notifications.page_comment.title",
    body_key: "my_app.notifications.page_comment.body",
    trigger_key: "my_app.notifications.page_comment.trigger",
    params: %i[name page comment],
    sample_params: { name: "Ada", page: "Getting Started", comment: "Hi" },
    default_channels: [:in_app],
    required_channels: [],
    available_channels: [:in_app, :email],
    scope: :root,
    creation_action: :create_page_comment_notification
  )
end
```

Notification type scopes are:

- `:global` - always rootless.
- `:root` - requires a root recording.
- `:optional_root` - may be root-scoped or rootless/global.

`config.layout` defaults to `nil`, which follows `RecordingStudio.configuration.layout` and then `"recording_studio/default_layout"`. Set a layout name, `false`, or `->(controller:) { ... }`. That default layout does not set `lang` or `dir`.

The top-nav bell shows the unread count in the page HTML when Accessible can list viewable roots in SQL. The menu opens on a skeleton of notification rows and requests the list the first time the bell opens. The empty message appears only when that request returns no items. Polling on `config.polling_interval_seconds` (default: 60 seconds) fetches the unread count only.

To add the menu to a host layout, include the engine helper and render it for the signed-in recipient:

```ruby
# app/helpers/application_helper.rb
module ApplicationHelper
  include RecordingStudioNotifications::MenuHelper
end
```

```erb
<%= recording_studio_notifications_async_menu(recipient: current_user, limit: 5) %>
```

The engine ships `recording-studio-notifications--notification-polling`. The standard loader is `lazyLoadControllersFrom("controllers", application)`. Do not add a call rooted at `controllers/recording_studio_notifications`.

## Usage

```ruby
notification = RecordingStudioNotifications.notify(
  notification_type: :page_comment,
  recipient: user,
  actor: Current.actor,
  notifiable: page,
  params: { name: "Ada", page: page.title, comment: comment.body },
  url: "/pages/#{page.id}",
  idempotency_key: "comments/#{comment.id}/recipient/#{user.id}",
  deliver_later: true
)
```

Send the same notification to many recipients:

```ruby
RecordingStudioNotifications.notify_each(
  recipients: users,
  notification_type: :page_comment,
  params: { name: "Ada", page: "Notes", comment: "Hi" },
  url: "/"
)
```

`notify_fan_out` is the async path. Register a scope, pass `recipient_scope:` and a required `idempotency_key`, and the job writes recipients in chunks. `notify_each` still returns the rows.

## Channels and preferences

The bundled `:in_app` adapter uses the channel architecture and marks an in-app delivery as delivered. Register additional adapters with:

```ruby
RecordingStudioNotifications.register_channel(:email, MyEmailAdapter.new)
```

Adapters must respond to:

```ruby
deliver(notification:, delivery:)
```

Required channels are always delivered. Optional channels are delivered only when selected by the type/default request and not disabled by the recipient's preference. When no channel remains, `notify` returns `nil` and writes nothing.

Webhook delivery is intentionally deferred: host apps may register a custom adapter backed by CaptainHook or another approved outgoing provider API.

## Authorization

The engine registers Accessible actions for viewing notifications and managing preferences when `RecordingStudioAccessible` is available. It defines a default `:view` action that defers to `authorized?(role: :view)` unless the host already defined `:view`. Root-scoped inbox visibility uses that action on the root recording. Preference pages use `:"recording_studio_notifications.manage_preferences"`. Types with `creation_action:` require that Accessible action before creation. Settings lists only types whose `visible_to` proc, when present, returns true for the recipient.

## JSON API

When Recording Studio API is loaded, this engine registers public endpoints with `RecordingStudioApi.register_endpoint` on every named API. It also registers the MCP type `Notification` on the public API with `RecordingStudioApi.register_recordable_type_api` (`operations: index, show`). There is no permission logic in RS_API or MCP.

| Name | Title | Verb | Path |
| --- | --- | --- | --- |
| `notifications_inbox` | Show Notifications | GET | `notifications` |
| `notifications_show` | Show notification | GET | `notifications/:id` |
| `notifications_mark_read` | Mark notification read | POST | `notifications/:id/mark_read` |
| `notifications.mark_unread` | Mark notification unread | POST | `notifications/:id/mark_unread` |
| `notifications.archive` | Archive notification | POST | `notifications/:id/archive` |
| `notifications.unarchive` | Unarchive notification | POST | `notifications/:id/unarchive` |
| `notifications.preferences` | Show notification preferences | GET | `notifications/preferences` |
| `notifications.update_preferences` | Update notification preferences | PATCH | `notifications/preferences` |

When Recording Studio MCP defines `register_tool`, `McpCopy.register!` registers named tools for both the public and operations surfaces. Hosts include `McpCopy.tool_names[:public]` on the public MCP server and `[:operations]` on operations. Both lists are the eight names below.

| Tool | Endpoint | Type |
| --- | --- | --- |
| `list_notifications` | `notifications_inbox` | `Notification` |
| `show_notification` | `notifications_show` | `Notification` |
| `mark_notification_read` | `notifications_mark_read` | `Notification` |
| `mark_notification_unread` | `notifications.mark_unread` | `Notification` |
| `archive_notification` | `notifications.archive` | `Notification` |
| `unarchive_notification` | `notifications.unarchive` | `Notification` |
| `list_notification_preferences` | `notifications.preferences` | `NotificationPreference` |
| `update_notification_preferences` | `notifications.update_preferences` | `NotificationPreference` |

This gem does not depend on `recording_studio_mcp`. Older MCP gems skip `register_tool`. The HTTP Title column is unchanged. MCP copy lives in `mcp_copy/descriptions.rb`. Recording Studio MCP advertises `endpoint.name` on tools/list for an endpoint-backed tool.

Inbox lists the signed-in person's notifications for this workspace, plus notifications with no workspace, newest first. Archived rows are left out. A row with the inbox turned off is left out. A notice still waiting on a grouped in-app delivery is left out. `page` starts at 1. `per_page` defaults to 25 and is capped at 25. The response has `records` and `meta` (`page`, `per_page`, `total_count`, `total_pages`).

Show, mark read, mark unread, and archive return not found for a missing row, an archived row, a row with the inbox turned off, another person's row, or a row in another workspace. Unarchive puts an archived inbox row back, using the same id. A row the person is not allowed to see returns forbidden.

Preferences lists the channel and cadence rows saved for that person, plus `notification_types` for every type that person may manage in this workspace. The saved rows cover every workspace. Each `notification_types` item has `channels` (`channel`, `required`, `enabled`, `saved`), `allowed_cadences`, `cadence`, and `cadence_saved`. `saved` / `cadence_saved` are true when a row exists, and false when the value is the default. Update preferences changes one optional channel, one cadence, or both. Copy `notification_type`, channel, and cadence from that list result. The bundled channel is `in_app`. Leave `enabled` out and that channel row stays as it is. Cadence values are `individual`, `daily`, `every_other_day`, `weekly`, `biweekly`, and `monthly`. A type may reject some of those. A required channel is always delivered, and a preference cannot turn it off. On the type edit page, a required channel is a checked, disabled checkbox. The preference API cannot turn it off. An unknown `notification_type` or `channel` returns 422. The message lists allowed values. `error.details[].code` is `invalid_notification_type` or `invalid_channel`. An unknown type with a cadence, or with neither channel nor cadence, is rejected the same way and writes nothing.

Each endpoint documents that JSON on OpenAPI `responses` `200`. Inbox `records` use the notification fields, and `meta.per_page` is at most 25. Show, mark read, mark unread, archive, and unarchive return one notification. Both preference endpoints return `records` and `notification_types`. `channel` is a registered channel or null. `cadence` is one of those cadence values or null.

`notify` and `notify_each` stay host emit. HTML clear-all is not an API endpoint.

## Migration from 0.24 to 0.25

0.25.0 is breaking. There is no compatibility path and no data migration. The full notes are in [CONFIGURATION](docs/recording_studio_notifications/CONFIGURATION.md#migration-from-024-to-025).

Gem authors and hosts:

1. Put `title_key:`, `body_key:`, `trigger_key:`, and `params:` on every `register`. `params` may be `[]`. `sample_params` must cover every declared param.
2. Remove `title_key:` and `body_key:` from `notify`, `notify_each`, and `notify_fan_out`.
3. Pass only declared params. A missing or unknown param raises.
4. Delete `config.strict_registration`.
5. Call `assert_notification_types_valid` from `recording_studio_notifications/test_helpers`.
6. Drain in-flight fan-out jobs, or they send the newly registered copy.

## Operations metrics

The engine registers site-wide notification metrics with Recording Studio Metrics (`notifications.sent_over_time`, `notifications.by_type`, `notifications.read_vs_unread`, `notification_deliveries.by_status`, `notification_deliveries.by_channel`). Staff with AdminRoot `:view` can read them via `Api::Access.can_view?`. `read_vs_unread` uses `Notification.read` / `Notification.unread`. `notification_deliveries.failed_by_channel_over_time` (Metrics `>= 0.7.2`, unit `count`) counts deliveries in the `failed` state bucketed by `updated_at` (set by `mark_failed!`; there is no separate failed_at column), with `from` / `to` / `interval` and `group_by=channel` (groups under `min_group_size` 5 fold into `other`). A delivery retried successfully since then is no longer counted. When Recording Studio Admin is present, All notifications shows a compact chart of that metric. Chart series use `{ x:, y: }` hashes (numeric `y`) so the Flatpack line chart can draw. The linked `recording_studio_notifications_failed_deliveries` screen lists those stored failed delivery rows with inline date, group-by, channel, and kind filters. The screen chart buckets the same filtered rows. Recipient shows email when the recipient record responds to `email`. The same section also shows notifications created per day from `notifications.sent_over_time` (Admin widget range, default `last_30_days`, or `last_7_days` / `last_90_days` when that preset is set), the five busiest types in the range, the read rate next to the previous stretch of the same length, and delivered versus failed deliveries per channel. Those three are aggregates on the notification and delivery tables. Notification activity repeats the daily chart with type, channel, and global versus root filters, and a daily table. Notification types lists every type with total, unread, read rate, failure rate, and last sent. Each row opens All notifications filtered by `notification_type`. Notification catalog lists every registered type with its trigger, a title and body preview, channels, cadence, and a missing-translation marker. The preview reads `title_key`, `body_key`, `trigger_key`, `params`, and `sample_params` from `register`. Counts include root-scoped and global rows, the same site-wide list the other admin screens use. This gem does not call `RecordingStudioMetrics::Api.register!`. Admin is optional and is not a gemspec dependency.

## UI

The engine provides:

- `/notifications` inbox (current-root view, including global/rootless notifications). Back follows the previous page. Close goes home. Clear all and Settings are in the page nav and fold into its menu on a phone.
- `/notifications/menu.json` top-nav menu payload (unread count, recent notifications, and menu HTML). `count_only=1` returns the unread count alone, with an ETag so an unchanged poll is `304`. The dropdown HTML is rendered when the bell opens.
- `/settings` lists notification types by category, one card per category. On a wide screen the cards use the left two columns of a three-column grid and stay left-aligned with the page title. Below that they are full width. A row opens that type in a dialog. `/settings/:type_key/edit` is the same form as a full page. Reset to defaults stays in the page nav.

The inbox list is wrapped in a FlatPack card with `border: :strong` and the card body's default padding. On a wide screen the card spans two of three grid columns and stays left-aligned. Below that it is full width. Unread rows keep a red mark and do not use a shaded background. On an unread row, the title is semibold in `text-(--surface-content-color)`, and the note and the time are semibold in `text-(--surface-muted-content-color)`. On a read row, the title, the note, and the time are regular weight in `text-(--surface-muted-content-color)`. A rollup header with unread items uses semibold `text-(--surface-content-color)` on its type label. A rollup header with none uses regular weight and `text-(--surface-muted-content-color)` on that label. The period and the time stay muted. Rollup child rows use the same title colors. The inbox view sets both colors in a style rule, so a host does not need a Tailwind rebuild for them. A rollup count sits on the top-left of its type icon. An individual unread row shows a larger red dot on the top-left of its type icon. The bell menu is Flatpack's notification dropdown with `style: :plain` and `divider: true`. Flatpack keeps the row wrapper, the hover wash, the link, and the rollup toggle. The menu block draws each row, including a rollup child. An unread title is semibold in `text-(--surface-content-color)`. Its note and time are semibold in `text-(--surface-muted-content-color)`. A read title, note, and time are regular weight in `text-(--surface-muted-content-color)`. An unread row draws the same larger red dot as the inbox, on the top-left of the icon. A rollup keeps the inbox count badge on that icon. Rows meet with no gap, and Flatpack's list rule separates them. The See all notifications footer stays. Menu JSON keys, unread counts, root scoping, and `inbox: false` exclusion stay the same. Those row classes live in the menu view and the notification helpers. The install generator's `@source` globs already cover both. Rebuild Tailwind after upgrading so the utilities are in the host stylesheet. This needs Flatpack `>= 0.1.353`. Each row and rollup header has 1.5rem (24px) of padding on every side, set in the inbox view so a host does not need those utilities compiled. Inbox, settings, and menu views use FlatPack components. Settings lists each notification type in a Flatpack list under its category. The row shows the type name and a short line for the channels that are on, plus the frequency when the person can change it or the type requires one. The row opens that type's edit page.

## Instrumentation

Subscribe to:

- `notify.recording_studio_notifications`
- `deliver.recording_studio_notifications`

## Validation

Run both suites from the repository root. `rake test:all` runs the gem suite, the dummy app suite, and prints one SimpleCov result for `app/` and `lib/`. That result counts lines Ruby can execute. A gem-only report is lower: `track_files` also counts lines such as `end` on files that suite never loads, and collation drops those once the dummy suite loads the file. The dummy suite includes system tests that drive the settings page in headless Chrome. Session reset clears storage for the Capybara server origin. Chrome 158 and later reject a `*` origin.

```bash
bundle exec rake test:all
```
