> **Architecture Documentation**
> *   **Canonical Source:** [bowerbird-app/recording_studio_notifications](https://github.com/bowerbird-app/recording_studio_notifications/tree/main/docs/recording_studio_notifications)
> *   **Last Updated:** December 22, 2026
>
> *Maintainers: Update the date above when modifying this file.*

---

# RecordingStudioNotifications Configuration

This document describes the real, current configuration surface for RecordingStudioNotifications.

---

## Quick Start

Run the install generator:

```bash
rails generate recording_studio_notifications:install
```

This does the following:

1. Mounts the engine in routes (`/recording_studio_notifications` by default).
2. Creates `config/initializers/recording_studio_notifications.rb`.
3. Optionally creates `config/recording_studio_notifications.yml` for environment overrides.

---

## Configuration Options

| Option | Type | Default | Description |
|---|---|---|---|
| `actor_resolver` | Proc | resolves `Current.actor` when available | Resolves the acting user when `actor:` is omitted from `notify`. |
| `current_root_resolver` | Proc | controller-based root resolver | Resolves the active root recording used by inbox visibility/scoping logic. Opening a notification from another root also writes that root through Root Switchable `switch_root` when that gem is loaded. |
| `admin_root_resolver` | Proc | `RecordingStudioAccessible.admin_root` when Accessible is loaded | Optional override for the AdminRoot recording. `resolve_admin_root` calls it and returns `nil` when the resolver is `nil` or returns blank. `:admin` settings visibility, `notify_admin`, the `:admin_root` recipient scope, and `current_root` inbox inclusion all read this recording. |
| `allowed_url_hosts` | Array | `[]` | Allowlist for absolute notification URLs. Relative paths are always allowed. A non-blank URL containing `\`, `\x00`–`\x1F`, `\x7F`, `U+0080`–`U+009F`, `U+2028`, or `U+2029` is rejected. Percent-encoded controls in the path, query, or fragment (`%0A`, `%00`, `%C2%85`, `%E2%80%A8`) are rejected after one decode. `%5C` stays allowed. A byte that is not valid UTF-8 after that decode (`%FF`, `%E9`) stays allowed, as does a space (`%20`), a plus sign, and UTF-8 text (`%C3%A9`). `%250A` stays allowed because one decode leaves the characters `%0A`. |
| `default_channels` | Array | `[:in_app]` | Fallback channels when a type omits `default_channels`. This does not override a type that already set `default_channels`. |
| `auto_default_channels` | Array | `[]` | Adds each listed channel to a type's effective defaults when that channel is in the type's `available_channels` and registered. Evaluated when defaults are resolved, so a host can set this before a sibling gem registers the channel. |
| `default_channel_overrides` | Hash | `{}` | Per-type replacement for effective default channels, keyed by type. Channels are symbols, kept only when available and registered, and required channels stay on. Saved preferences still win. |
| `deliver_later` | Boolean | `true` | Whether deliveries enqueue via ActiveJob by default. |
| `queue_name` | Symbol/String | `:default` | Queue used by notification delivery jobs. |
| `raise_on_delivery_error` | Boolean | `false` | If true, delivery exceptions bubble; if false, errors are captured/logged. |
| `polling_interval_seconds` | Integer | `60` | Polling cadence for the unread count. The menu list loads when the bell opens. |
| `rollup_reservation_timeout` | ActiveSupport duration | `15.minutes` | Releases an interrupted rollup reservation for a later scheduler retry. |
| `rollup_delivery_enabled` | Boolean | `false` | Enables scheduled external rollup dispatch after channel adapters and scheduler are ready. |
| `unsubscribe_expires_in` | ActiveSupport duration | `1.year` | Lifetime of a signed public unsubscribe link. The link only turns one optional channel off. |

---

## Ruby Initializer (Recommended)

```ruby
RecordingStudioNotifications.configure do |config|
  config.actor_resolver = -> { Current.actor }
  config.current_root_resolver = ->(controller:) do
    controller.send(:current_root_recording) if controller.respond_to?(:current_root_recording, true)
  end
  # Optional. Defaults to RecordingStudioAccessible.admin_root.
  # config.admin_root_resolver = -> { RecordingStudioAccessible.admin_root }

  config.allowed_url_hosts = [Rails.application.routes.default_url_options[:host]].compact
  config.default_inbox_scope = "current_root" # or "all"
  config.default_channels = [:in_app]
  config.auto_default_channels = []
  config.default_channel_overrides = {}
  config.deliver_later = true
  config.queue_name = :default
  config.raise_on_delivery_error = false

  # Top-nav menu polling interval (seconds)
  config.polling_interval_seconds = 60

  # Enable only after configuring a recurring scheduler and rollup-capable adapters.
  config.rollup_delivery_enabled = false

  # Signed unsubscribe links. Mailers need the same host for an absolute URL.
  config.unsubscribe_expires_in = 1.year
end
```

---

## YAML and config.x Overrides

The engine supports the same keys from:

1. `config/recording_studio_notifications.yml` via `config_for`
2. `config.x.recording_studio_notifications`
3. Initializer block overrides

Example YAML:

```yaml
development:
  polling_interval_seconds: 30
  deliver_later: true
  queue_name: default

production:
  polling_interval_seconds: 60
  deliver_later: true
  queue_name: notifications
```

Example `config.x`:

```ruby
config.x.recording_studio_notifications.polling_interval_seconds = 45
config.x.recording_studio_notifications.deliver_later = true
```

---

## Notification Type Registration

Register types in the initializer with `config.notification_types.register(...)`.

```ruby
RecordingStudioNotifications.configure do |config|
  config.notification_types.register(
    :page_comment,
    label_key: "my_app.notifications.page_comment.label",
    category: :page,
    description_key: "my_app.notifications.page_comment.description",
    title_key: "my_app.notifications.page_comment.title",
    body_key: "my_app.notifications.page_comment.body",
    trigger_key: "my_app.notifications.page_comment.trigger",
    params: %i[name page comment],
    sample_params: { name: "Ada", page: "Getting Started", comment: "Hi" },
    icon: :chat_bubble_left_ellipsis,
    default_channels: [:in_app],
    available_channels: [:in_app],
    allowed_cadences: %i[individual daily weekly monthly],
    default_cadence: :weekly,
    required_cadence: nil,
    scope: :optional_root,
    audience: :user,
    visible_to: nil
  )
end
```

`audience` is optional. It defaults to `:user`. Pass `:admin` for staff kinds. Settings shows an Admin badge on those rows. The Admin catalog lists `User` or `Admin`. `category` stays the topic group. `notification_types.for_audience(:admin)` returns matching types sorted by key. An unknown audience raises `ArgumentError`.

`visible_to` is an optional proc. It receives the signed-in settings recipient. For a `:user` type, `nil` keeps the type on every settings page. A falsey result hides the type from that recipient and ignores posted preferences for it. For an `:admin` type, `visible_to?` fails closed unless `resolve_admin_root` is present and Accessible `authorized?(actor:, recording:, role: :view)` is true. An explicit `visible_to` proc must also pass. Delivery still accepts the type.

`channel_options` is an optional hash of per-channel settings. The registry stores it on the type with symbol keys and freezes the hashes. Omitting it stores `{}`. A top-level key other than the documented register options still raises `ArgumentError`.

```ruby
config.notification_types.register(
  :page_comment,
  label_key: "my_app.notifications.page_comment.label",
  title_key: "my_app.notifications.page_comment.title",
  body_key: "my_app.notifications.page_comment.body",
  trigger_key: "my_app.notifications.page_comment.trigger",
  params: %i[name page comment],
  sample_params: { name: "Ada", page: "Getting Started", comment: "Hi" },
  channel_options: {
    email: {
      individual_mailer: "PageCommentMailer",
      rollup_mailer: "PageCommentRollupMailer"
    }
  }
)
```

### Catalog preview

`title_key`, `body_key`, `trigger_key`, and `params` are required. `params` may be `[]`. `sample_params` must name every declared param. The registry freezes that hash. A key that is not a full I18n key raises `ArgumentError`. Registration does not check that the locale files exist yet. Hosts often add I18n load paths after boot, and development loads translations lazily.

| Option | Required | Used for |
| --- | --- | --- |
| `title_key` | Yes | Title copied onto each row, and the catalog preview |
| `body_key` | Yes | Body copied onto each row, and the catalog preview |
| `trigger_key` | Yes | Sentence for when the type is sent |
| `params` | Yes, may be empty | Names `notify` must pass |
| `sample_params` | Must cover `params` | Placeholder values in the catalog |

`notify`, `notify_each`, and `notify_fan_out` do not take `title_key` or `body_key`. Passing either raises `ArgumentError`. The call's `params` must include every declared name and no others. The row stores the registered keys and those params, so later edits to the type do not rewrite history.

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

RecordingStudioNotifications.notify(
  notification_type: :page_comment,
  recipient: user,
  params: { name: user.name, page: page.title }
)
```

When Recording Studio Admin is loaded, the All notifications section links to Notification catalog (`recording_studio_notifications_notification_catalog`). The table has one row per registered type. Columns are the type label, the trigger, title, body, channels (default and required), cadence (default and allowed), and translation. A language filter lists `I18n.available_locales`. Title, body, and the trigger use `Translation.display` with `sample_params` in that locale. A title, body, or trigger key missing in the selected locale shows "Missing translation". The screen does not read a saved notification and does not send anything. It is not loaded when Recording Studio Admin is absent.

Gems and hosts can check the contract in Minitest:

```ruby
require "recording_studio_notifications/test_helpers"

class NotificationContractTest < ActiveSupport::TestCase
  include RecordingStudioNotifications::TestHelpers

  test "registered types resolve in every locale" do
    assert_notification_types_valid
  end
end
```

`assert_notification_types_valid` checks each registered title, body, and trigger in the given locales (default `I18n.available_locales`) with fallback off, checks that `sample_params` covers `params`, and checks that the rendered title and body contain no `%{...}`. A missing trigger warns and does not fail. `assert_notified(type, recipient: nil, params: {})` returns the latest matching row. `recipient: nil` does not filter. `params` is a subset. `{}` does not constrain params.

### Notification Cadence Rules

Notification cadence controls when enabled channels deliver notifications and how source notifications are grouped in the in-app inbox.

- `allowed_cadences` lists the recipient-selectable values. Supported values are `:individual`, `:daily`, `:every_other_day`, `:weekly`, `:biweekly`, and `:monthly`.
- `default_cadence` applies when no recipient-specific override exists.
- `required_cadence` forces one value and disables recipient selection when preference support is enabled.
- Omitting all cadence options preserves immediate behavior with `allowed_cadences: [:individual]` and `default_cadence: :individual`.

The registry rejects an empty allowed-cadence list and requires both the default and required cadence, when present, to be included in `allowed_cadences`.

### Cadence Preference Storage

Recipient-specific cadence overrides share the notification preferences table with channel preferences, but use a distinct row shape:

| Preference | `channel` | `enabled` | `cadence` |
| --- | --- | --- | --- |
| Channel setting | Channel name | Boolean | `NULL` |
| Cadence override | `NULL` | `NULL` | Cadence name |

Use the separate APIs to keep these concerns isolated:

```ruby
RecordingStudioNotifications::Preference.set!(
  recipient: user,
  notification_type: :page_comment,
  channel: :email,
  enabled: true
)

RecordingStudioNotifications::Preference.set_cadence!(
  recipient: user,
  notification_type: :page_comment,
  cadence: :daily
)

RecordingStudioNotifications::Preference.cadence_for(
  recipient: user,
  notification_type: :page_comment,
  default: :weekly
)
```

Saving a type's default cadence deletes its recipient override. Reading cadence never creates a preference row. Required cadence values take precedence over stored overrides.

### Notification settings

`GET /settings` groups the types a person can change. Each category is a card. On a wide screen those cards sit in the left two columns of a three-column grid, the same measure as the inbox list, and line up with the page title. Below that they are full width. Each row shows the channels and frequency that are on, ends with a chevron, and opens that type in a dialog. `GET /settings/:type_key/edit` is the same form as a full page, with a back link to the list.

- Channels are checkboxes for the registered channels on that type. A required channel is checked and disabled, with helper text. It is not saved as a preference.
- Unchecking every optional channel, when none are required, saves `enabled: false` for each optional channel.
- Frequency is a select when rollups are on, the type allows more than one cadence, and it does not require one. Choosing the default cadence removes the override. Another allowed value saves an override.
- A required cadence shows a disabled Frequency select.
- A request that sends cadence and omits `channels` leaves channel rows alone. The edit form always sends `channels` when the type has an optional channel, including when every box is unchecked.
- Saving from the dialog closes it and refreshes the list in place. Saving from the full page returns to the list with a notice.
- Reset to defaults is registered with `register_page_nav`. The default layout draws it in the top-right page nav. Confirming it posts and deletes saved channel and cadence rows for the types on the list. Hidden `visible_to` types stay as they are.
- Unknown types, the generic type, and types `visible_to` hides return 404.

Channel and Frequency fields do not show help text under the control. Cadence still decides when the type is delivered through enabled channels and how its source notifications are grouped in the inbox.

### Inbox Grouping

Active, authorized notifications are grouped in the inbox using the recipient's effective cadence and time zone. The recipient time zone is used when available; otherwise the application time zone is used. A stored row whose type is no longer registered stays in the database and is left out of the inbox, the bell menu, the unread count, and the JSON inbox.

- `:individual` notifications remain separate rows.
- `:daily`, `:every_other_day`, `:weekly`, `:biweekly`, and `:monthly` notifications render as collapsible type sections.
- Weeks start on Monday. Two-day and biweekly periods use stable fixed anchors.
- The newest group in each type section starts expanded, and pagination preserves whole groups.
- The compact notification menu uses the same grouping data, ordered by each group's newest source notification.

Grouping is display-only. Source notifications retain their independent read and archive state.

The inbox supports marking all unread source notifications in a visible group as read. The bulk action re-resolves the group from the recipient's active, authorized notifications in the current inbox scope before updating rows. Expanding or collapsing a group never changes notification state, and the global unread badge remains a count of unread source notifications.

### Cadence-Aware Delivery

`individual` cadence preserves the existing delivery pipeline: each source notification is sent through each enabled channel immediately.

For grouped cadences, the engine still creates one source notification and one delivery audit row per enabled channel. Grouped external-channel rows remain pending for the Phase 6 rollup scheduler and include deterministic metadata:

- `rollup: true`
- `rollup_key`
- `cadence`
- `period_starts_at`
- `period_ends_at`

The rollup key combines recipient, notification type, channel, effective cadence, and period start. The immediate delivery job skips these deferred rows. In-app rows remain immediate because the source notifications are already available in their inbox group.

### Rollup Scheduler

Run this task from the host application's recurring scheduler, such as cron, Solid Queue recurring tasks, or the deployment platform scheduler:

```bash
bundle exec rake recording_studio_notifications:deliver_rollups
```

The task delivers only closed periods when `rollup_delivery_enabled` is true. It transactionally reserves all rows with one `rollup_key`, calls the channel adapter once through `deliver_rollup`, and passes that key as `idempotency_key`. Failed rows remain retryable on later runs, while reservations older than `rollup_reservation_timeout` are released for crash recovery. Grouped external notification creation requires an adapter that implements `deliver_rollup`; otherwise the engine raises before source and delivery records are created.

A grouped external adapter must implement both the existing immediate-delivery method and a rollup method:

```ruby
def deliver(notification:, delivery:)
  # Individual cadence delivery.
end

def deliver_rollup(notifications:, deliveries:, rollup_key:, cadence:, period_starts_at:, period_ends_at:, idempotency_key:)
  # Send one channel-specific rollup. Use idempotency_key with the provider when supported.
end
```

### Rollout Checklist

1. Deploy migrations and leave `rollup_delivery_enabled` disabled; existing types remain immediate unless configured otherwise.
2. Configure allowed/default cadence values, verify inbox grouping, and enable recipient cadence selection.
3. Implement and validate `deliver_rollup` for every external channel that will allow grouped cadence.
4. Configure a recurring host scheduler for `recording_studio_notifications:deliver_rollups`.
5. Enable `rollup_delivery_enabled` and monitor failed deliveries, reservation recovery, and provider idempotency behavior.

### Scope Rules

- `:global` must be rootless.
- `:root` requires `root_recording`.
- `:optional_root` supports both root-scoped and rootless notifications.

### Icon Rules

- Icons use Heroicons v2 symbol names.
- Omitted `icon:` defaults to `:bell`.
- Menu/inbox UI uses the registered icon per notification type.

---

## Recipient scopes

`notify_fan_out` takes a scope name, not a relation. Register the name on the host:

```ruby
RecordingStudioNotifications.register_recipient_scope(:all_users) { User.all }

RecordingStudioNotifications.register_recipient_scope(:page_comment_viewers) do |context|
  # context.actor, context.recording, context.notifiable, context.root_recording
  User.where.not(id: context.actor&.id)
end
```

A scope with no block arguments is called with none. Any other scope receives one context object. Return an `ActiveRecord::Relation` when the audience is large so the job can load it in batches. Return an array when the recipients are already resolved. The job never serializes that relation.

The engine registers `:admin_root` by default. It calls `RecordingStudioAccessible.actors_with_access(recording:, minimum_role: :view)` on `context.root_recording` or `resolve_admin_root`, then returns those distinct actors. A missing AdminRoot or Accessible returns an empty list. Hosts can replace the scope with `register_recipient_scope(:admin_root)`.

`notify_admin(notification_type:, idempotency_key:, **attributes)` sends a registered `:admin` type through that scope. It raises `ArgumentError` when the type is missing or not `:admin`. It returns `nil` when AdminRoot is missing. Otherwise it calls `notify_fan_out` with `recipient_scope: :admin_root` and `root_recording` set to the AdminRoot.

## Notification Menu Polling

The top-nav bell shows the unread count in the page when Accessible can list viewable roots in SQL. The menu opens on a skeleton of notification rows, then the list loads the first time the bell opens. Polling fetches the unread count only.

- Menu endpoint: `/notifications/menu.json` (under your mount path). Opening the bell requests this URL and the response includes the unread count, recent items, and rendered menu HTML. A failed menu request shows "Couldn't load notifications". The next open tries again.
- Count endpoint: the same URL with `count_only=1`. The body is `{ "unread_count": N }`. It does not include menu HTML.
- The bell sends `root_recording_id` on the count request when the page already resolved a root. The poll uses that root and does not run the root-switch before_action. A root the actor cannot view is ignored, and the poll resolves the current root inside the action instead.
- The count response sends an `ETag` and `Last-Modified` from the actor, the inbox scope, the root, the unread count, and the newest `updated_at` in that scope. A repeat request with `If-None-Match` returns `304` when that state is unchanged, and `200` when it changes. The gem's Stimulus controller stores the ETag and sends it on the next poll.
- On the SQL path the count is `InboxScope.unread_count`. Without SQL root ids it is the unread total after the per-row visible check.
- Poll interval is controlled by `polling_interval_seconds`.
- Non-positive values are normalized to `60` seconds.

The poll ETag does not include the flash. A pending notice stays in the session for the next page. The bell keeps the root id from the page that rendered it until that page loads again.

The poll controller inherits the host `ApplicationController`, so authentication and the actor callback still run. Page work on that controller does not. Set the callback names to skip:

```ruby
config.menu_poll_skipped_before_actions = [:redirect_open_signup_onboarding]
```

`authenticate_user!`, `set_current_actor`, `set_recipient`, and `verify_authenticity_token` raise if you list them. An unknown name raises when the app boots. The root-switch before_action is already skipped on the poll. Hosts do not add it here.

---

## Load Order and Precedence

Configuration merge order (later wins):

1. Defaults in `RecordingStudioNotifications::Configuration`
2. `config/recording_studio_notifications.yml`
3. `config.x.recording_studio_notifications`
4. Initializer (`RecordingStudioNotifications.configure`)

---

## Runtime Access

```ruby
RecordingStudioNotifications.configuration.polling_interval_seconds
RecordingStudioNotifications.configuration.deliver_later
RecordingStudioNotifications.configuration.to_h
```

---

## Troubleshooting

| Issue | Solution |
|---|---|
| YAML values not applying | Ensure `config/recording_studio_notifications.yml` has valid YAML and environment keys. |
| `config.x` ignored | Verify keys are set in the active environment file. |
| Polling too frequent/slow | Set `polling_interval_seconds` to a suitable positive integer in initializer/YAML/config.x. |

---

## Internationalization

Customer and Admin chrome (All notifications, notification analytics, and failed
deliveries) lives under `recording_studio.notifications.*` in
`config/locales/en.yml`. The engine does not ship other languages and does not
depend on Recording Studio Internationalization. Hosts copy those keys into
their own locale files.

Type labels and descriptions are full I18n keys (`label_key`, `description_key`)
resolved when a screen renders, in the viewer's locale. The built-in generic
type uses `categories.system`, `types.generic.label`, and
`types.generic.description`. Notification rows store `title_key`, `body_key`,
and `params`. `#title` and `#body` translate those keys in the current locale.
An unknown key falls back to the default locale, then to `missing.text`. Inbox
counts use `one` and `other` on `inbox.count`, `inbox.unread`, and
`inbox.unread_aria`. `inbox.heading` interpolates those phrases. Compact dates
are `formats.compact_day`, `formats.compact_month`, and
`formats.compact_day_with_year`.

Channel adapters render in the recipient's locale. Call
`RecordingStudioNotifications.with_recipient_locale(notification.recipient)`
and read `notification.title` inside the block. `recipient.locale` is used when
it is one of `I18n.available_locales`. Otherwise the locale is
`I18n.default_locale`. `delivery_payload_for` already wraps the fallback title
and body in that locale.

---

## Migration from 0.24 to 0.25

0.25.0 is a breaking release. There is no compatibility path and no data migration. Rows already store `title_key` and `body_key`. New sends copy those keys from the registered type.

Gem authors and hosts:

1. On every `register`, pass `title_key:`, `body_key:`, `trigger_key:`, and `params:` (an empty array is allowed). Pass `sample_params:` that includes every declared param.
2. Delete `title_key:` and `body_key:` from `notify`, `notify_each`, and `notify_fan_out`. Passing either raises `ArgumentError`.
3. Pass only the declared params. A missing name raises. An unknown name raises.
4. Delete `config.strict_registration` if you set it. The setting is gone.
5. Add `assert_notification_types_valid` to the test suite. The gem ships English only, so a gem suite passes `locales: [:en]`. A host passes `I18n.available_locales`.
6. Drain in-flight fan-out jobs before upgrading, or accept that they send the newly registered copy. A queued `NotifyJob` that still carries `title_key` raises.

The channel adapter contract, rollup API, and preference contract are unchanged. Notification catalog no longer fills a preview from a saved notification.

## File Reference

- `lib/recording_studio_notifications/configuration.rb`
- `lib/recording_studio_notifications/copy.rb`
- `lib/recording_studio_notifications/engine.rb`
- `config/locales/en.yml`
- `lib/generators/recording_studio_notifications/install/templates/recording_studio_notifications_initializer.rb`

---

Happy configuring.
