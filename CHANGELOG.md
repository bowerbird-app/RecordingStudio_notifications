# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).


## [Unreleased]

## [0.33.0] - 2026-12-31

### Changed
- Development and dummy Gemfiles pin Recording Studio `~> 7.17` / `v7.17.0`, Flatpack `~> 0.5` / `v0.5.42`, Accessible `~> 0.71` / `v0.71.0`, API `~> 1.34` / `v1.34.0`, Metrics `~> 0.12` / `v0.12.0`, Trashable `~> 1.4` / `v1.4.0`, Icons `~> 0.6` / `v0.6.0`, Logs `~> 0.10` / `v0.10.0`, and Moveable `~> 6.2` / `v6.2.0`. Dummy also pins Notifications Email `~> 0.9` / `v0.9.0`, Commentable `~> 0.13` / `v0.13.0`, Root Switchable `~> 0.23` / `v0.23.0`, Cache `~> 0.11` / `v0.11.0`, Internationalization `~> 0.4` / `v0.4.0`, Admin `~> 2.35` / `v2.35.0`, and Orderable `~> 0.13` / `v0.13.0`. These are development and test dependencies. Gemspec runtime ranges are unchanged.
- Dummy API initializer sets `config.root_type = "Workspace"` and drops `api_management_authorization_required` for API 1.26.
- `notifications_page_heading` escapes title and subtitle text so Recording Studio 7.17 does not render raw HTML in `<title>`, the page heading, or `og:title`. Apostrophes stay apostrophes.
- Dummy `simplecov` pin loosens from `~> 0.22` to `~> 1.3` so the patched 1.3.3 line can resolve.
- Dummy Puma is `8.2.1`. Dummy Brakeman is `8.1.1`. Dummy `net-ssh` stays `7.3.10`.
- `.ruby-version` moves to `3.3.14`.
- Security: lockfile-only dependency updates (bcrypt 3.1.22, bootsnap 1.27.1, debug 1.13.3, devise 5.0.4, kamal 2.13.0, nokogiri 1.20.0, puma 8.2.1, rdoc 8.2.0, simplecov 1.3.3).

### Upgrade notes
- Bump to `0.33.0`. No migration.
- Hosts that pin these companion gems should move to the tags above. Gemspec floors stay the same.
- Hosts on API `>= 1.26` set `config.root_type` and drop `api_management_authorization_required`.
- Hosts on Recording Studio 7.17 get escaped notification page titles from this gem. No host change.

## [0.32.2] - 2026-12-23

### Changed
- The top-nav bell opens on a FlatPack skeleton of notification rows instead of a loading spinner. The skeleton uses the same divided list padding as the loaded menu.

### Upgrade notes
- Bump to `0.32.2`. No migration.
- Channel gems need no change.

## [0.32.1] - 2026-12-22

### Fixed
- Inbox, bell menu, unread count, and the JSON inbox skip stored notifications whose type is no longer registered. Those rows stay in the database. Creating a notification with an unregistered type is still rejected. Marking a stored row read still works after its type is removed.
- A failed bell menu request shows "Couldn't load notifications" instead of leaving the loading spinner. The next open tries the menu again.

### Upgrade notes
- Bump to `0.32.1`. No migration.
- Hosts that removed a notification type can leave the old rows. The inbox, the bell, the unread badge, and `notifications_inbox` leave those rows out.
- Reload the notifications JavaScript so a failed menu request uses the error state.

## [0.32.0] - 2026-12-22

### Added
- `config.admin_root_resolver` returns the AdminRoot recording. The default calls `RecordingStudioAccessible.admin_root` when Accessible is loaded. `configuration.resolve_admin_root` returns that recording, or `nil` when the resolver is `nil` or returns blank.
- Types with `audience: :admin` stay off settings and `PreferenceCatalog` unless the recipient has Accessible `:view` on that AdminRoot. An explicit `visible_to:` proc still has to pass.
- The engine registers a default `:admin_root` recipient scope. It lists distinct actors from `RecordingStudioAccessible.actors_with_access` at `:view` or stronger on `context.root_recording` or the resolved AdminRoot.
- `RecordingStudioNotifications.notify_admin` fans out a registered `:admin` type to that scope with `root_recording` set to the AdminRoot. It raises `ArgumentError` when the type is missing or not `:admin`. It returns `nil` and enqueues nothing when AdminRoot is missing.
- Under `default_inbox_scope = "current_root"`, inbox, bell, and menu queries also include rows whose `root_recording_id` is the AdminRoot. Accessible `:view` on that root still gates the row.

### Upgrade notes
- Bump to `0.32.0`. No migration.
- Hosts that already set Accessible `admin_root_resolver` need no extra notifications resolver. Override `config.admin_root_resolver` only when notifications should use a different recording. Set it to `nil` to disable admin notifications.
- `:admin` types hide from settings unless Accessible can resolve AdminRoot and the recipient can view it. Replace host `SiteStaff` helpers and per-type `visible_to:` procs that only checked staff.
- Sibling gems can call `notify_admin` on every host. Hosts without an AdminRoot get a no-op.
- Register `:admin` types that `notify_admin` sends with `scope: :root` or `scope: :optional_root`. A `:global` type cannot store the AdminRoot.
- Channel gems need no change.

## [0.31.0] - 2026-12-22

### Added
- `notification_types.register` accepts optional `audience:` (`:user` or `:admin`, default `:user`). Types expose `admin?` and `user?`. `notification_types.for_audience` returns matching types sorted by key. An unknown audience raises `ArgumentError`.
- Settings tags `:admin` types with an Admin badge. The Admin Notification Catalog lists an Audience column (`User` / `Admin`).

### Upgrade notes
- Bump to `0.31.0`. No migration. Existing `register` calls that omit `audience:` stay `:user`.
- `visible_to:`, inbox filtering, the bell menu, delivery, and preference persistence are unchanged.
- Hosts that hid staff kinds with `category:` can keep that category and set `audience: :admin` instead.

## [0.30.0] - 2026-12-22

### Added
- `GET /settings/:type_key/edit` and `PATCH /settings/:type_key` edit one notification type. Choosing a row on `GET /settings` opens that form in a dialog. The same URL is the full page. Saving in the dialog closes it and updates the list. Saving on the full page returns to the list.

### Changed
- Notification settings groups types in Flatpack cards. Each row ends with a right chevron. On a wide screen the cards use the left two columns of a three-column grid and stay left-aligned with the page title. Below that they are full width.
- Channels are checkboxes. A required channel is checked and disabled, with helper text. Frequency is a select.
- `PATCH /settings` is gone. `ChannelSelectHelper`, `notification_settings_controller.js`, and the `.rsn-required-channel-chip`, `.rsn-settings-type-list`, and `.rsn-settings-type-row` styles are gone.
- The dummy lockfile pins `rubyzip` `3.9.0`.

### Upgrade notes
- Bump to `0.30.0`. No migration.
- Hosts that override `settings/show` drop that override. The gem list is the settings page.
- `Preference.set!`, `Preference.set_cadence!`, `Preference.reset!`, and the preferences JSON API are unchanged.
- `recording_studio_notifications_email` and `recording_studio_notifications_push` need no change.
- Delete a copied `.rsn-required-channel-chip`, `.rsn-settings-type-list`, or `.rsn-settings-type-row` rule. The settings views no longer include those styles.

## [0.29.0] - 2026-12-21

### Added
- `config.auto_default_channels` adds listed channels to a type's effective defaults when the type includes that channel in `available_channels` and the channel is registered.
- `config.default_channel_overrides` replaces a type's effective default channels. Required channels stay on. Saved preferences still win.

### Changed
- Unregistered optional channels are skipped in notify, fan-out, settings, and preference APIs. A sibling gem can list `:push` in `available_channels` or `default_channels` before the push adapter is loaded.
- `notify` and `notify_fan_out` still raise `ArgumentError` when a required channel is unregistered, or when the caller passes an unregistered channel.

### Upgrade notes
- Bump to `0.29.0`. No migration.
- Types may list optional channels that are not registered yet. Delivery, settings, and preference APIs skip those channels until the adapter is registered.
- A missing required channel, or `notify(..., channels: [:unregistered])`, still raises `ArgumentError`.
- `config.default_channels` is still the fallback when a type omits `default_channels`. It does not override a type that already set `default_channels`.
- Hosts that want push on by default for every type that offers it can set `config.auto_default_channels = [:push]`. Use `config.default_channel_overrides` to replace one type's defaults.

## [0.28.0] - 2026-12-21

### Added
- Notification settings include Reset to defaults in the default layout's page nav. It asks for confirmation, then clears the signed-in person's saved channel and frequency choices for every type on that page. Hidden `visible_to` types keep their saved rows. `Preference.reset!` deletes those rows for a recipient and a list of types.

### Changed
- Dummy and development lockfiles pin `action_text-trix` `2.1.21` and `crass` `1.0.10`.

### Upgrade notes
- Bump to `0.28.0`. No migration.
- Hosts that copied the settings template should register Reset to defaults with `register_page_nav` and `data: { turbo_method: :post, turbo_confirm: ... }`. The default layout draws that action in the top-right page nav. `POST /settings/reset` and `Preference.reset!(recipient:, notification_types:)` stay the write path.

## [0.27.5] - 2026-12-17

### Changed
- Settings page nav keeps an explicit back link to the inbox. It no longer draws a close (×) control, including when `return_to` is in the query string.

### Upgrade notes
- Bump to `0.27.5`. No migration.
- Hosts that copied the settings template and still call `flat_pack_page_nav` without a block keep a close control when `return_to` is present, and keep a home close if they pass `anchor_href`. Switch that call to the block form with only `nav.with_back` so the bar has no ×.

## [0.27.4] - 2026-12-17

### Changed
- The inbox page nav keeps history back, Clear all, and Settings. It no longer draws a close (×) control that goes home.

### Upgrade notes
- Bump to `0.27.4`. No migration.
- Hosts that copied the inbox template and still pass `anchor_href` keep a home close control. Drop `anchor_href` and `anchor_tooltip` from that `flat_pack_page_nav` call so the bar has no ×.

## [0.27.3] - 2026-12-10

### Fixed
- The inbox back control follows the previous page. Close still goes home. A notification, settings, and unsubscribe still use their own back links.

### Changed
- Inbox Clear all and Settings are page nav actions. On a wide screen they sit in the top bar. Below 768px they fold into that bar's menu, with the other page actions. They use that bar's ghost style. Clear all still patches the inbox and drops off the bar, and the phone menu, once nothing unread is left. Settings stays.

### Upgrade notes
- Bump to `0.27.3`. No migration.
- Hosts that copied the inbox template and still pass `back_href` keep a fixed back link. Drop `back_href` and `back_tooltip` so Flatpack uses history back. Keep `anchor_href` for close.
- Delete a host copy of `notifications/_title.html.erb`. Clear all and Settings are no longer rendered there. Register them with `register_page_nav` if a copied inbox still draws its own actions. The clear-all Turbo Stream removes those links. It no longer replaces `#notifications-title`.

## [0.27.2] - 2026-12-09

### Fixed
- Saving None for a notification type and reloading the settings page left that type on None. Choosing Email, or any other channel, put the select back on None. None stays selected after a reload, and choosing a channel replaces it.

### Upgrade notes
- Bump to `0.27.2`. No migration. Reload the notifications JavaScript so the settings page uses the fixed channel select.

## [0.27.1] - 2026-12-09

### Changed
- Development and dummy Gemfiles pin Flatpack `~> 0.2` / `v0.2.33`. The gemspec floor is `flat_pack` `>= 0.2.33`.
- Notification settings no longer force the accordion to `overflow: visible` or raise `.flat-pack-select-wrapper` with `z-index`. Channel and frequency menus use the Flatpack select popover, which draws in the top layer so a later row and the next collapse do not cover the open menu.

### Upgrade notes
- Bump to `0.27.1`. No migration.
- Hosts need Flatpack `>= 0.2.33`. A lock on `0.1.x` or on Flatpack `0.2.32` and earlier will not resolve. `~> 0.2` is enough once the lock is at `0.2.33` or newer.
- Reload Flatpack JavaScript and rebuild Tailwind so `inset-auto` is generated. Do not rerun `flat_pack:install`.
- Delete any host copy of the old settings rules that set `overflow: visible` on the accordion or `z-index` on `.flat-pack-select-wrapper`. The menu is no longer positioned inside the field.

## [0.27.0] - 2026-12-09

### Added
- `notifications.preferences` and `notifications.update_preferences` also return `notification_types`. Each item is a type the signed-in person may manage, with channels (including `required` and whether `enabled` is `saved` or the default), `allowed_cadences`, `cadence`, and `cadence_saved`. Saved `records` are unchanged.
- `update_notification_preferences` rejects an unknown `notification_type` or `channel` with a validation error whose details include `invalid_notification_type` or `invalid_channel` and the allowed values. An unknown type with a cadence or with no channel or cadence is rejected the same way. Nothing is written.

### Changed
- The `list_notifications` / `notifications_inbox` title is `Show Notifications`.
- `list_notification_preferences` and `update_notification_preferences` copy tell the agent that valid `notification_type`, `channel`, and cadence values come from the list result.

### Upgrade notes
- Bump to `0.27.0`. No migration. Existing preference `records` are unchanged. Clients that read the new `notification_types` array can copy `notification_type`, channel, and cadence from it before calling `notifications.update_preferences`.
- HTTP 422 bodies for those preference errors still use API `invalid_input`. The machine code is in `error.details[].code` (`invalid_notification_type` or `invalid_channel`). The message lists allowed values. MCP keeps the message and drops the code.

## [0.26.4] - 2026-12-08

### Changed
- The `list_notifications` tool description tells the agent the person can ask them to watch notifications. To watch this account's inbox, subscribe to `inbox://` or to `inbox.changed` with no recording id. The agent is told only that the inbox changed, then calls `list_notifications` to read the new notices.

### Upgrade notes
- None required.

## [0.26.3] - 2026-12-08

### Changed
- The unread poll (`GET /notifications/menu.json?count_only=1`) returns `{ "unread_count": N }` and does not render menu HTML. Opening the bell still requests the menu without `count_only` and receives the dropdown HTML.
- The poll sends `ETag` and `Last-Modified` from the actor, the inbox scope, the root, the unread count, and the newest notification `updated_at` in that scope. A repeat request with `If-None-Match` returns `304` when that state is unchanged, and `200` when it changes. The bell stores the ETag and sends it on the next poll.
- The bell sends `root_recording_id` on the poll when the page already has a root. The poll uses that root and does not run the root-switch before_action. A root the actor cannot view is ignored, and the poll resolves the current root inside the action.
- Host page before_actions can be skipped on the poll with `config.menu_poll_skipped_before_actions`. Authentication and the actor callback still run.

### Upgrade notes
- Bump to `0.26.3`. No migration. The menu JSON shape is unchanged. `count_only=1` is still `{ "unread_count": N }`. The menu response is still `unread_count`, `notifications`, `polling_interval_seconds`, and `menu_html`. The public API response schemas from 0.26.2 are unchanged. The bell poll is not one of those eight endpoints.
- Hosts do not have to change code. The poll still inherits `ApplicationController`, so sign-in and the actor callback keep running.
- To skip page work on the poll, set `config.menu_poll_skipped_before_actions` to those callback names. An onboarding redirect is the usual one. Do not list `authenticate_user!`, `set_current_actor`, `set_recipient`, or `verify_authenticity_token`. Those names raise. An unknown name raises at boot.
- The root-switch before_action is already skipped on the poll. Do not add it to the list. Without `root_recording_id`, the poll still resolves the current root after authentication, so the badge stays on the selected workspace.

## [0.26.2] - 2026-12-08

### Fixed
- The eight notification API endpoints document a 200 JSON body. `notifications_inbox` returns `records` and `meta` (`page`, `per_page`, `total_count`, `total_pages`). `notifications_show`, `notifications_mark_read`, `notifications.mark_unread`, `notifications.archive`, and `notifications.unarchive` return one notification. `notifications.preferences` and `notifications.update_preferences` return `records`. Preference `channel` lists registered channels. Preference `cadence` lists `individual`, `daily`, `every_other_day`, `weekly`, `biweekly`, and `monthly`. MCP and OpenAPI docs can show that output.
- The development and dummy lockfiles update `websocket-driver` to 0.9.2 (`CVE-2026-144293`, `CVE-2026-144294`, `GHSA-q3c8-h5pg-2836`, `GHSA-xr87-hm5c-qpwp`). The gemspec does not depend on it. Rails pulls it in through Action Cable.

### Upgrade notes
- None required.

## [0.26.1] - 2026-12-04

### Added
- `Api.register!` calls `RecordingStudioApi.register_recordable_type_api` for `Notification` on the public API with `operations: %i[index show]`. MCP 0.54.1 requires that registration before `notifications_inbox`, `notifications_show`, and `notifications_mark_read` can be listed on the public MCP server. Endpoint names and paths are unchanged. The type is not registered on named APIs.

### Upgrade notes
- Bump to `0.26.1`. No migration. Gemspec floors stay the same. Hosts that include those three tools on public MCP need this registration; inbox HTTP behavior is unchanged.

## [0.26.0] - 2026-12-04

### BREAKING
- The advertised MCP names for three notification endpoints are now underscores: `notifications_inbox`, `notifications_show`, and `notifications_mark_read`. Recording Studio MCP advertises `endpoint.name` on tools/list. HTTP paths stay `notifications`, `notifications/:id`, and `notifications/:id/mark_read`. Named-tool registration keys stay `list_notifications`, `show_notification`, and `mark_notification_read`. The other five endpoint names (`notifications.mark_unread`, `notifications.archive`, `notifications.unarchive`, `notifications.preferences`, `notifications.update_preferences`) are unchanged.

### Upgrade notes
- Bump to `0.26.0`. No migration.
- MCP clients that called `notifications.inbox`, `notifications.show`, or `notifications.mark_read` should call `notifications_inbox`, `notifications_show`, and `notifications_mark_read`.
- Hosts that include `list_notifications`, `show_notification`, and `mark_notification_read` do not change `include_tools`. Point those named tools at the new endpoint names if a host copies the mapping by hand.

## [0.25.0] - 2026-12-04

### BREAKING
- Registration is the only definition of a notification's copy, params, and trigger. `register` requires `title_key:`, `body_key:`, `trigger_key:`, and `params:` (`params` may be an empty array). `sample_params:` must cover every declared param.
- `notify`, `notify_each`, and `notify_fan_out` no longer accept `title_key:` or `body_key:`. Passing either raises `ArgumentError`. The row still stores those keys, copied from the type at send time.
- Param checks are always on. A missing declared param raises. An unknown param raises.
- `config.strict_registration` is removed. There is no warning path.
- Notification catalog renders every row from the registration and `sample_params`. It no longer reads a saved notification. A title, body, or trigger missing in the selected locale shows "Missing translation".
- `require "recording_studio_notifications/test_helpers"` adds `assert_notification_types_valid` and `assert_notified`.

### Upgrade notes
- Bump to `0.25.0`. No migration. Saved rows keep their keys.
- Move `title_key`, `body_key`, and `trigger_key` onto `register`. Declare `params` and a covering `sample_params`.
- Delete `title_key:` and `body_key:` from every `notify`, `notify_each`, and `notify_fan_out` call. Pass only the declared params.
- Delete `config.strict_registration`.
- Add `assert_notification_types_valid` to the suite. Gem suites pass `locales: [:en]`.
- Drain in-flight fan-out jobs before upgrading, or they send the newly registered copy. A queued `NotifyJob` that still includes `title_key` raises.
- The channel adapter contract, rollup API, and preference contract are unchanged.

## [0.24.0] - 2026-12-04

### Added
- `register` accepts optional `title_key`, `body_key`, `trigger_key`, and `sample_params`. The keys are full I18n keys, checked the same way as `label_key`. `sample_params` is a frozen hash used to fill placeholders in a preview. Omit any of them and existing registrations stay valid. `notify` is unchanged.
- When Recording Studio Admin is loaded, All notifications links to Notification catalog. The table lists every registered type, the trigger, a title and body preview in the selected language, channels, and cadence. A type with no title or body key uses the newest saved notification of that type. With none, the cell says "No example yet". A type with no trigger says "No trigger described".

### Upgrade notes
- Bump to `0.24.0`. No migration.
- Existing `register` calls keep working. Set the new keys when you want the catalog to show a prepared preview. Until then, the catalog uses a saved notification of that type, or "No example yet".
- Hosts do not need a code change. The screen appears only when Recording Studio Admin is installed.

## [0.23.1] - 2026-12-04

### Fixed
- The bell menu stays inside the window. While the bell is open, the panel is appended to `document.body`, and Flatpack positions it from viewport coordinates. Flatpack's popover leaves the panel in place. A top bar with `backdrop-filter` (Flatpack's `.fp-layout-top-nav` uses `blur(0)`) then becomes the containing block for `position: fixed` and shifts the panel by the bar's offset. `Button::Dropdown` already appends its menu to `document.body`. This gem does the same for the bell panel. The positioning fix belongs in Flatpack's popover.
- A long rollup child title in the bell ellipsizes, with space before the time. The child row is a flex item, so it needs `min-w-0` or the title and the time stay on one line at the full title width.
- Stimulus no longer requests doubled controller paths such as `controllers/flat_pack/flat_pack/...` and `controllers/recording_studio_notifications/recording_studio_notifications/...`. Those paths come from a lazy-load root that already includes the namespace. The install generator no longer adds `lazyLoadControllersFrom("controllers/recording_studio_notifications", application)`. The dummy keeps a single `lazyLoadControllersFrom("controllers", application)`. Flatpack's own installer already uses that root. The doubled `controllers/flat_pack` line was only in this dummy.
- The dummy lockfile updates `rack` to 3.2.9 (`CVE-2026-142590`, `CVE-2026-142594`, `GHSA-58mf-c3jj-277p`) and `image_processing` to 2.2.2 (`GHSA-jm85-wxjw-3vv5`, `GHSA-v99p-m5vm-fqqc`). Those gems were already on `main` at the vulnerable versions. The advisories were published after the last green Security run. The gem does not depend on either. `ruby-vips` is not required at boot, because the CI image has no libvips library.

### Upgrade notes
- Bump to `0.23.1`. No migration.
- Delete `lazyLoadControllersFrom("controllers/recording_studio_notifications", application)` from `app/javascript/controllers/index.js` if that line is present. Keep `lazyLoadControllersFrom("controllers", application)`.
- Channel gems do not register this controller. No change for them.

## [0.23.0] - 2026-12-03

### BREAKING
- Notification types store translation keys. `register` takes `label_key:` and `description_key:` (full I18n keys in the registering gem's namespace). `label:` and `description:` are rejected. The type no longer freezes a string at boot. `NotificationType#localized_label` and `#localized_description` resolve the key in the current locale.
- `notify`, `notify_each`, and `notify_fan_out` take `title_key:`, `body_key:`, and `params:`. `title:` and `body:` are rejected. The notification row stores the keys and a jsonb `params` hash. `#title` and `#body` render that key in the current locale.
- The migration `20261203010000` deletes every row in `recording_studio_notifications_replies`, then `recording_studio_notifications_deliveries`, then `recording_studio_notifications_notifications`. Preference rows stay. It then drops `title` and `body` and adds `title_key` (required), `body_key`, and `params` (jsonb, default `{}`). `down` is irreversible. This is a pre-launch cutover. Saved English sentences cannot be converted into keys.
- Channel adapters render in the recipient's locale. `RecordingStudioNotifications.with_recipient_locale` uses `recipient.locale` when that value is one of `I18n.available_locales`, otherwise `I18n.default_locale`. `delivery_payload_for` returns title and body already rendered in that locale. In-app screens still render later, in the viewer's locale.
- Inbox, menu JSON, settings, unsubscribe, and admin screens render through the same resolvers. An unknown key logs an error. In test and development `Translation.translate` raises `RecordingStudioNotifications::UnknownTranslation`. Screens use `Translation.display`, which falls back to the default locale and then to `recording_studio.notifications.missing.text` ("Notification"). The screen never shows the words "Translation missing".
- API and MCP notification objects still have `title` and `body`. Those fields are the rendered sentence for the locale in effect when the response is built, not stored columns.

### Added locale keys
- `recording_studio.notifications.types.generic.label`
- `recording_studio.notifications.types.generic.description`
- `recording_studio.notifications.missing.text`

### Removed locale keys
- `recording_studio.notifications.types.generic` (it was a string; it is now a hash with `label` and `description`)

### Upgrade notes
- Bump to `0.23.0` and run the new migration. Expect existing notifications, deliveries, and replies to be deleted. Preferences remain.
- Replace every `register(..., label:, description:)` with `label_key:` and `description_key:`. Put the strings in the registering gem's locale file. Do not resolve them at boot.
- Replace every `notify` / `notify_each` / `notify_fan_out` call that passes `title:` or `body:` with `title_key:`, `body_key:`, and `params:`.
- Host locale files that copied `types.generic` as a string need the `label` and `description` keys, plus `missing.text`.
- Email and push adapters must render with `RecordingStudioNotifications.with_recipient_locale(notification.recipient)`. Read `notification.title` and `notification.body` inside that block, or use `delivery_payload_for`, which already does. Stop reading a `title` or `body` column.

## [0.22.5] - 2026-12-02

### Fixed
- The bell opens on the loading spinner. "No recent notifications" is shown only after the menu request returns no items. A failed request leaves the spinner, and the next open tries again.

### Upgrade notes
- Bump to `0.22.5`. No migration. `recording_studio_notifications_async_menu` takes the same arguments.

## [0.22.4] - 2026-12-02

### Changed
- The notification menu list loads the first time the bell opens. Later opens reuse it, and the next open loads it again when the unread count has changed. The open menu shows a loading spinner until that list arrives.
- Polling fetches the unread count only (`GET /notifications/menu.json?count_only=1`). The page does not request the menu on connect. On the SQL path the count is `InboxScope.unread_count`. Without SQL root ids, the badge stays empty in the page and one count request fills it. That count is `InboxScope.unread_total` after the per-row visible check.

### Upgrade notes
- Bump to `0.22.4`. No migration. `recording_studio_notifications_async_menu` takes the same arguments.
- A client that expected `menu.json` to return menu HTML on an interval should send `count_only=1` for the count, and request the menu without that param when it needs the list.

## [0.22.3] - 2026-12-02

### Changed
- The bell shell renders the viewer's unread count in the page HTML. The count uses the menu's inbox scope (`config.default_inbox_scope`, default `current_root`) and `InboxScope.unread_count` when Accessible can list viewable roots in SQL. Without that list, the shell leaves the badge empty. A `COUNT` on that path would include roots the viewer cannot see. The menu list still loads after render and still polls.

### Upgrade notes
- Bump to `0.22.3`. No migration. `recording_studio_notifications_async_menu` takes the same arguments. Hosts that render it get the count in the first HTML.

## [0.22.2] - 2026-12-01

### Fixed
- The notification show subtitle uses the registered type label (`types.<key>`, then the label passed to `register`) instead of a humanized type key.
- English copy includes `categories.system`. The built-in generic type uses that category, and `types.generic` is its label.
- `inbox.count`, `inbox.unread`, and `inbox.unread_aria` use `one` and `other`. The count inside `inbox.heading` is those phrases.

### Changed
- Compact dates read `formats.compact_day` (`%b %-d`), `formats.compact_month` (`%b %Y`), and `formats.compact_day_with_year` (`%b %-d, %Y`).
- Removed unused keys `layout.title`, `menu.see_all`, and `admin.notifications_over_time.series`. The menu footer stays Flatpack's see-all label. The over-time chart series name stays `admin.notification_activity.series`.

### Upgrade notes
- Bump to `0.22.2`. No migration.
- Host locales that copied `inbox.count`, `inbox.unread`, or `inbox.unread_aria` as one string need `one` and `other`.
- Override `formats.compact_day`, `formats.compact_month`, and `formats.compact_day_with_year` to change date order.
- Drop `layout.title`, `menu.see_all`, and `admin.notifications_over_time.series` from host locale files.
- Translate a show subtitle with `types.<key>`. Without that key, the subtitle is the registered label.

## [0.22.1] - 2026-12-01

### Added
- Notification settings shows “Manage notifications and how you receive them” under the page title.

### Fixed
- Settings shows a required channel as a locked chip inside the channel select, with no remove control, and the form still submits that channel. An optional in-app channel can be removed and added again.
- `notifications.update_preferences` with a channel and no `enabled` leaves that channel row unchanged.

### Upgrade notes
- Bump to `0.22.1`. No migration. Hosts that render the gem settings view get the subtitle. A replaced settings view is unchanged.
- Callers can omit `enabled` when they are not changing a channel. A required channel on the settings page is no longer a removable select chip.

## [0.22.0] - 2026-11-30

### Added
- Site admin analytics on All notifications: notifications over time, the five busiest types, read rate against the previous stretch, and sent versus failed deliveries per channel. Notification activity is the ranged chart with type, channel, and global versus root filters, plus a daily table. Notification types lists each type with total, unread, read rate, failure rate, and last sent. Each type opens All notifications filtered to that type. Admin stays optional. No new tables.

### Fixed
- Development and dummy locks use `websocket-driver` 0.9.1 (`websocket-extensions` 0.3.0) so Bundler Audit is clear of GHSA-pf93-24xc-xgxc.

### Changed
- The dummy admin shell uses Recording Studio's default layout. The custom admin layout and the dummy access-count button are gone. Accessible draws the avatars.

### Upgrade notes
- Bump to `0.22.0`. No migration. Admin is still not a gemspec dependency. Hosts that mount Admin see the new widgets and screens on All notifications. Hosts without Admin are unchanged. The dummy layout change does not apply to hosts.

## [0.21.2] - 2026-11-23

### Added
- Named MCP tools for the existing notification endpoints, on both the public and operations APIs: `list_notifications` (`notifications.inbox`), `show_notification` (`notifications.show`), `mark_notification_read` (`notifications.mark_read`), `mark_notification_unread` (`notifications.mark_unread`), `archive_notification` (`notifications.archive`), `unarchive_notification` (`notifications.unarchive`), `list_notification_preferences` (`notifications.preferences`), and `update_notification_preferences` (`notifications.update_preferences`). Types are `Notification` and `NotificationPreference`. `McpCopy.register!` no-ops when Recording Studio MCP is not loaded. This gem still does not depend on `recording_studio_mcp`.

### Fixed
- Dummy Puma is `8.1.2` so `bin/bundler-audit` is clean of GHSA-4v6q-hvv7-49h9 and GHSA-rhww-p99c-hgj9. Dummy `net-ssh` is `7.3.10` for GHSA-hjwv-j52r-xcg7 and GHSA-qcf4-j55x-72hv.
- Dummy Brakeman is `8.1.1`. Dummy `.ruby-version` is `3.3.14` so `bin/brakeman --ensure-latest` is clean of CVE-2026-132825. Gem development `.ruby-version` stays `3.3.6`.

### Upgrade notes
- Bump to `0.21.2`. There is no migration. Gemspec floors stay the same. This gem still does not depend on `recording_studio_mcp`.
- Dummy `.ruby-version` is `3.3.14`. Hosts stay on `>= 3.3.0`.
- Hosts that load MCP `0.40.0` or newer include `McpCopy.tool_names[:public]` on the public MCP server and `[:operations]` on operations. Both lists are the eight named tools. Named tools need MCP `register_tool` (MCP `0.43.0` shape, `0.45.2` current). Older MCP gems skip those calls. Authorization stays Recording Studio Accessible. HTTP endpoint names are unchanged.

## [0.21.1] - 2026-11-19

### Fixed
- `handle_reply` accepts a reply when the recipient can view `notification.recording`, including when they cannot view the root. A notification with no recording, or a recording the recipient cannot view, still uses the root check. The inbox, the menu, and show keep the root check.

### Upgrade notes
- Bump to `0.21.1`. There is no migration. This gem still grants nothing. A reply asks Accessible `authorized_action?(action: :view, recording:)` for the notification recording, then for the root.

## [0.21.0] - 2026-11-19

### Changed
- Development and dummy Gemfiles pin Recording Studio `~> 7.8` / `v7.8.0`, Flatpack `~> 0.2` / `v0.2.0`, Accessible `~> 0.58` / `v0.58.0`, API `~> 1.21` / `v1.21.2`, Metrics `~> 0.10` / `v0.10.0`, Trashable `~> 1.3` / `v1.3.0`, Icons `~> 0.5` / `v0.5.0`, Logs `~> 0.9` / `v0.9.0`, and Moveable `~> 6.1` / `v6.1.0`.
- Dummy Gemfile pins Root Switchable `~> 0.17` / `v0.17.0`, Cache `~> 0.8` / `v0.8.0`, and Admin `~> 2.20` / `v2.20.0`. Commentable stays `v0.12.1`, Internationalization stays `v0.3.1`, and Notifications Email stays `v0.5.4`.
- The dummy drops the manual `flat_pack/heroicons` importmap pin and the icon controller entries in `install_page.html`. Admin and sidebar icons use `shield-check`.

### Upgrade notes
- Bump to `0.21.0`. This gem ships no new migration. Gemspec floors stay the same.
- Hosts MUST run the Recording Studio 7.4, 7.5 and 7.7 migrations if they have not.
- flat_pack 0.2.0 is supported; hosts moving to 0.2 must remove the manual `flat_pack/heroicons` importmap pin and any `flat-pack--icon` controller registration.
- Compare [v0.20.0...v0.21.0](https://github.com/bowerbird-app/RecordingStudio_notifications/compare/v0.20.0...v0.21.0).

## [0.20.0] - 2026-11-19

### Added
- `RecordingStudioNotifications.register_reply_handler` stores a reply handler separately from the notification type registry. Re-registering a type does not remove the handler. Registering a handler again for the same type replaces it. `replyable?(type)` is true only when a handler is registered.
- `notify` and `notify_fan_out` accept an optional `thread_key:` string. It is stored on the notification and is not interpreted. `handle_reply` does not take it and does not pass it as a handler argument. The handler can read `notification.thread_key`.
- `RecordingStudioNotifications.reply_target(delivery_id:, channel: nil)` returns the notification and recipient for a delivery id, or nil. Pass `channel:` to match that channel only. Omit it to match the id on any channel. Channel gems use this instead of querying the tables. Confirm the delivery id, usually with a signed token, before calling it.
- `RecordingStudioNotifications.handle_reply` returns a `ReplyResult` (`ok`, `rejected(reason)`, `duplicate`, `failed(reason)`) and does not raise for those outcomes. Reasons are symbols. The reply row stores channel, idempotency key, status, and reason. It does not store the body or attachments. `attachments` is an Array of `ActiveStorage::Blob` and may be empty.
- The unique reply key is `(channel, idempotency_key)`. A key is unique inside one channel. The same string on another channel is a different reply. A handler error rolls the claim back, so the same key can be retried. A second call after ok or a handler rejection returns duplicate and does not call the handler. `:recipient_mismatch`, `:not_visible`, and `:not_replyable` are not stored, so a replay returns `rejected` again.
- `reply.recording_studio_notifications` reports `type`, `channel`, `outcome`, and `reason`. The payload has no body.
- Migration `add_inbound_replies_to_recording_studio_notifications` adds nullable `thread_key` on notifications and the `recording_studio_notifications_replies` table.

### Upgrade notes
- Bump to `0.20.0`. Run `bin/rails generate recording_studio_notifications:migrations`, then `bin/rails db:migrate`. The migration is additive. Existing `notify` and `notify_fan_out` calls stay valid. Their return values are unchanged.
- Register a reply handler for each type that should accept replies. A channel gem resolves `reply_target` and calls `handle_reply`. This gem does not depend on `notifications_email` or Messages. Those gems will build on this API.
- A handler returns `ReplyResult.ok` or `ReplyResult.rejected(:some_reason)`. Raise only for an unexpected failure. A raised handler returns `failed(:handler_error)` and removes the claim. Any other return value returns `failed(:invalid_result)` and removes the claim.
- Do not put an address or other personal data in a reason symbol.
- Read `notification.metadata` with string keys. Symbol keys are not present after save.
- The handler runs inside the claim transaction. Enqueue jobs, broadcast, or call `notify` from `after_commit`. A rollback does not cancel work that already left the transaction.

## [0.19.5] - 2026-11-19

### Changed
- Development and dummy Gemfiles pin Recording Studio `v7.7.2`, Flatpack `v0.1.380`, Accessible `v0.55.0`, API `v1.19.0`, Metrics `v0.9.2`, Trashable `v1.2.3`, Icons `v0.4.2`, Logs `v0.8.2`, and Moveable `v6.0.3`.
- Dummy Gemfile pins Commentable `v0.12.1`, Root Switchable `v0.16.1`, Cache `v0.7.1`, Internationalization `v0.3.1`, and Admin `v2.19.1`. Notifications Email stays `v0.5.4`.
- `view_component` is `~> 4.19`. Dummy `simplecov` is `~> 0.22`.
- Dummy `config/recording_studio_api.yml` lets API 1.19 boot. Dummy copies API migration `add_owner_to_recording_studio_api_api_clients` so an API client can store `owner`.

### Upgrade notes
- Bump to `0.19.5`. This gem ships no new migration. Gemspec floors stay the same.
- Hosts MUST run the Recording Studio 7.4, 7.5, and 7.7 migrations (`add_recording_studio_recordings_root_type_creation_index`, `enforce_recording_studio_recording_root_invariant`, and `replace_recording_studio_recordings_root_index`) before writing with Recording Studio 7.7. The dummy app does not copy those migrations.
- Hosts on Recording Studio API `v1.19.0` need `config/recording_studio_api.yml` and `add_owner_to_recording_studio_api_api_clients`.

## [0.19.4] - 2026-11-17

### Changed
- The eight notification API tools use these display titles.
  - `notifications.inbox` is Show inbox.
  - `notifications.show` is Show notification.
  - `notifications.mark_read` is Mark notification read.
  - `notifications.mark_unread` is Mark notification unread.
  - `notifications.archive` is Archive notification.
  - `notifications.unarchive` is Unarchive notification.
  - `notifications.preferences` is Show notification preferences.
  - `notifications.update_preferences` is Update notification preferences.

### Upgrade notes
- None needed. Only the displayed titles changed.

## [0.19.3] - 2026-11-17

### Changed
- Mark read, mark unread, archive, unarchive, and preference update declare `required_role: :view`. Those writes are the recipient's own inbox state, so a view-only API key can call them. Index, show, and preference read stay on the GET default.

### Upgrade notes
- Bump to `0.19.3`. No migration. Development and dummy Gemfiles stay on Recording Studio API `v1.2.1`, which accepts `required_role` on `register_endpoint`.
- When a later API release enforces the key role on endpoints with no record id or `scope_id: false`, these inbox writes stay available to a view-only key. Unset writes default to edit.

## [0.19.2] - 2026-11-17

### Changed
- The eight notification API tools now say, in plain language, what they do, which values they accept, and which fields they return. The tools are `notifications.inbox`, `notifications.show`, `notifications.mark_read`, `notifications.mark_unread`, `notifications.archive`, `notifications.unarchive`, `notifications.preferences`, and `notifications.update_preferences`.

### Upgrade notes
- None needed. Tool behavior is unchanged.

## [0.19.1] - 2026-11-16

### Fixed
- Member endpoints pass `scope_id: false`. `:id` is a notification row. Recording Studio API 0.26 raises `ConfigurationError` at registration without `recordable_type:` or `scope_id: false`.
- Inbox and member lookup follow the token root. Rootless notifications stay included. A token cannot read or change that recipient's notifications on another root.
- `POST notifications/:id/unarchive` restores an archived inbox notification. Show, mark read, mark unread, and archive still return not found for an archived row.

### Changed
- Gemspec requires `recording_studio` `>= 7.1, < 8.0` and `recording_studio_api` `>= 1.1, < 2.0`.
- Development and dummy Gemfiles pin Recording Studio `v7.3.0` and API `v1.1.0`. API 1.1 requires Logs `>= 0.8.0` and Moveable `>= 5.0, < 6.0`, so those pins are `v0.8.0` and `v5.0.0`.

### Upgrade notes
- Bump to `0.19.1`. No migration. `0.19.0` already shipped.
- Install `recording_studio` `>= 7.1, < 8.0` and `recording_studio_api` `>= 1.1, < 2.0`. API 1.1 requires Recording Studio `>= 7.1.0`, Logs `>= 0.8.0, < 1.0`, and Moveable `>= 5.0, < 6.0`.
- Inbox and member routes return the token root plus rootless rows. Notifications on another root are not found.
- Unarchive an archived inbox notification with `POST notifications/:id/unarchive`. Other member actions still return not found for archived rows.

## [0.19.0] - 2026-11-16

### Removed
- `RecordingStudioNotifications::Hooks` and `RecordingStudioNotifications.configuration.hooks`.
- The engine initializers that ran `before_initialize`, `after_initialize`, and `on_configuration`.
- `extend_model` and `extend_controller`.
- `hooks_registered` from `Configuration#to_h`.

### Changed
- `Services::Notify` and `Services::FanOut` run `before_service`, `around_service`, and `after_service` on `RecordingStudio.configuration.hooks` (`RecordingStudio::Hooks`).
- `Notify` still runs those hooks after validation and authorization, around create and deliver. It still returns the notification, or `nil` when no channel remains.
- `FanOut` still runs those hooks once per inserted recipient, after the insert and before the chunk commits.
- `before_service` and `after_service` receive the service class, `RecordingStudioNotifications::Services::Notify` or `RecordingStudioNotifications::Services::FanOut`. `around_service` still receives the service instance.
- `notify.recording_studio_notifications` is unchanged.
- The `recording_studio` gemspec requirement stays `>= 7.0, < 8.0`.

### Upgrade notes
- Bump to `0.19.0`. No migration. There is no compatibility shim.
- Delete registrations on `RecordingStudioNotifications.configuration.hooks`. Register those blocks on `RecordingStudio.configuration.hooks`.
- The registry is shared. Filter by the service class. From `around_service`, call the block for every other service.
- `before_initialize`, `after_initialize`, `on_configuration`, `extend_model`, and `extend_controller` on this gem are removed. This gem does not re-fire those lifecycle events on the core registry.
- `configuration.to_h` no longer includes `hooks_registered`.

## [0.18.1] - 2026-11-16

### Fixed
- The notification menu, the inbox index, and a rollup group's next page load the rows they show. They no longer build every visible notification before keeping a page. The unread total is still a `COUNT` of the whole visible relation.

### Upgrade notes
- Bump to `0.18.1`. No migration. No new config. No public API change.
- When Accessible lists viewable roots and rollup delivery is off, each group is one row. The menu uses `ORDER BY` and `LIMIT`. The index and a group's next page add `OFFSET`.
- When rollup delivery is on, a group that is shown still includes every notice in that group. Notices in groups that are not on the page stay unloaded.
- When Accessible cannot list root ids, `visible_notification?` still runs on each candidate row before the page is cut. A hidden root stays hidden.

## [0.18.0] - 2026-11-15

### Changed
- Gemspec requires `recording_studio` `>= 7.0, < 8.0`, `recording_studio_accessible` `>= 0.44.0, < 1.0`, and `recording_studio_metrics` `>= 0.9.0, < 1.0`.
- Development and dummy Gemfiles pin Recording Studio `v7.0.0`, Accessible `v0.44.0`, Metrics `v0.9.0`, Trashable `v0.17.0` (`require: false`), and API `v0.23.4`. Dummy also pins Root Switchable `v0.15.1`, Admin `v2.16.0`, Internationalization `v0.3.0`, and Notifications Email `v0.5.3`. Flatpack stays `v0.1.356`. Logs stays `v0.7.4`, Moveable `v4.1.1`, Commentable `v0.7.0`, Cache `v0.6.3`, and Icons `v0.2.1`. `view_component` stays `4.19.0`. Both lockfiles use Puma `8.1.0`.
- Roots are created with `RecordingStudio.create_root_recording!(recordable, actor:)`. `root_recording_for` only finds a root and returns nil when there is none.
- Dummy `RecordingStudio.configure` sets `config.authorize_write` so a present actor may write, including a new root where `root_recording` is nil. It does not set `allow_unauthorized_writes`.
- Dummy kept-recording lookups use `Recording.kept`. Trashable 0.16 removed `recording_studio_trashable_kept_sql`.
- Dummy Admin initializer sets `config.layout` (`engine_layout` was removed in Admin 2.7). The admin layout name stays `"admin"`.
- The dummy does not replace Admin's page nav partial. Admin draws section links with `page_nav_button_group`.
- Root Switchable 0.15 refuses the switch page without Accessible `:view` on the current root. Dummy tests that open or post that page grant `:view` on the first all-workspaces root. The open list of every workspace stays.
- The inbox still applies root view in SQL with `authorized_root_recording_ids(actor:, role: :view)` when Accessible supports that query.
- Metrics authorization reads `RecordingStudioAccessible.admin_root` when `admin_root_resolver` is set, then Admin `access_recording_resolver`. Admin 2.15 removed `site_admin_recording_resolver`.

### Upgrade notes
- Bump to `0.18.0`. No notifications migration. Recording Studio 7 stores `root_recording_id` on events. Run core migration `add_root_recording_id_to_recording_studio_events` if that column is missing. The dummy copies it as `20261115090000` because `20261114090000` is already the inbox index.
- Install Recording Studio `>= 7.0, < 8.0`, Accessible `>= 0.44.0, < 1.0`, and Metrics `>= 0.9.0, < 1.0`.
- `root_recording_for` only finds a root. Create one with `RecordingStudio.create_root_recording!(recordable, actor:)`. A second call returns the same root and does not append another event.
- Set `config.authorize_write` and pass an actor on writes. A new root is authorized with `root_recording` nil. Do not set `allow_unauthorized_writes`.
- Replace `recording_studio_trashable_kept_sql` with `Recording.kept`. Trashable stays query-helpers only. The dummy does not boot that engine and does not add `purge_at`.
- The inbox SQL path is unchanged. A rootless row stays. A row on any other root stays only when that id is in `authorized_root_recording_ids(actor:, role: :view)`. Trashed roots stay out.
- Set Accessible `admin_root_resolver` for site metrics. `site_admin_recording_resolver` is gone.

## [0.17.0] - 2026-11-14

### Changed
- The inbox, the bell, and the JSON inbox apply root view in SQL when Accessible answers `authorized_root_recording_ids_supported?`. The filter is `authorized_root_recording_ids(actor:, role: :view)`. A rootless row stays. A row on any other root stays only when that id is in the set. When the method is missing or the authorization service does not implement it, the inbox keeps the per-row `visible_notification?` check.
- Trashed roots are left out in SQL on our side. A row whose root has `trashed_at` set is not listed, counted, or cleared.
- Unread totals are a live `COUNT` of the visible unread rows. There is no stored counter.
- Clear all is one `update_all` on those rows. It sets `cleared_at` and `updated_at`. `read_at` stays blank.
- `visible_in_inbox` excludes a pending in-app rollup with `NOT EXISTS`.
- The JSON inbox still takes `page` and `per_page`. The query uses `LIMIT` and `OFFSET`. `total_count` is a `COUNT`.

### Added
- Partial index `idx_rsn_notifications_inbox` on `(recipient_type, recipient_id, created_at, id)` where `archived_at` is null and `inbox` is true, ordered by `created_at` and `id` descending.
- Partial index `idx_rsn_notifications_unread` on `(recipient_type, recipient_id)` where `read_at`, `cleared_at`, and `archived_at` are null and `inbox` is true.

### Upgrade notes
- Bump to `0.17.0`. Run `bin/rails generate recording_studio_notifications:migrations`, then `bin/rails db:migrate`.
- The gemspec floor for `recording_studio_accessible` stays `~> 0.18`. The SQL root check needs Accessible `0.39.0`. Hosts on an older Accessible keep the per-row check. The Gem Updates bot raises the floor.
- `page` and `per_page` are unchanged. There is no cursor. Clear all still leaves `read_at` blank.
- Development and dummy Gemfiles pin Accessible `v0.39.0`. Dummy manage-access lists actors with `access_management_actor_scope`.

## [0.16.1] - 2026-11-14

### Fixed
- The menu example that hides a denied mention keeps an allowed workspace first in the all-workspaces list. The switch-page helper grants `:view` on the alphabetically first workspace, and a random name sometimes made the denied workspace first. The bell then showed that mention, which is the access check working. `inbox_scope=all` still hides a row the viewer cannot see.

### Upgrade notes
- Bump to `0.16.1`. No migration and no gemspec change. Notification behavior is unchanged.

## [0.16.0] - 2026-11-14

### Added
- `RecordingStudioNotifications.notify_fan_out` enqueues one `FanOutJob`. The job arguments are GlobalIDs for the actor, recording, notifiable, and root recording, plus a named `recipient_scope`. Register scopes with `register_recipient_scope`. The job never receives a relation. `notify` stays synchronous. `notify_each` stays synchronous and returns rows.
- Fan-out requires `idempotency_key`. The job checks the type, title, channels, URL, root match, and `creation_action` once, then writes in chunks of 1,000. Each chunk loads preferences once, applies cadence, time zone, and `available_for?` per recipient, and inserts notifications with `ON CONFLICT DO NOTHING` on the partial `(recipient_type, recipient_id, idempotency_key)` index. The first write wins, including `inbox`. Deliveries are inserted only for the notification ids that statement inserted. `created_at` and `updated_at` are set. `inbox: false` skips `:in_app`.
- Rollup metadata is stored on each delivery from that recipient's cadence and time zone. A chunk shares one timestamp. Deferred deliveries do not get a delivery job. `RollupDeliveryJob` is unchanged.
- Each chunk, after it commits, enqueues one `FanOutDeliveryJob` for deliveries that belong to that chunk's recipients and idempotency key and are still pending and immediate. A retry sends rows the previous attempt committed but did not enqueue. The job calls `adapter.deliver` once per delivery. A second run skips a delivery that is already delivered, failed, or processing. Email and push adapters are unchanged. `DeliveryJob.perform(notification_id)` stays the single-notification job and uses the same claim. A chunk whose deliveries are all deferred enqueues nothing.
- `before_service`, `around_service`, `after_service`, and `notify.recording_studio_notifications` run once per inserted recipient inside the fan-out job. A retry that inserts no new rows does not run them again.

### Changed
- The dummy system-notification broadcast and the dummy page-comment hook call `notify_fan_out`. The comment hook uses the `:page_comment_viewers` scope and one idempotency key per comment. The broadcast uses the `:all_users` scope.

### Upgrade notes
- Bump to `0.16.0`. No migration.
- Register a recipient scope, then call `notify_fan_out` with `recipient_scope:` and an `idempotency_key`. One key covers the whole fan-out. The existing partial unique index dedupes per recipient. A retry does not change the first `inbox` flag or the first set of channels. A retry enqueues pending immediate deliveries for the recipients in each chunk, including when the first attempt committed and crashed before enqueue. A delivery that is already delivered, failed, or processing is not sent again. The job marks a pending immediate delivery processing before `adapter.deliver`, then delivered afterward unless the adapter already finished it.
- `notify` and `notify_each` are unchanged. Adapters still implement `deliver(notification:, delivery:)`. A grouped channel still implements `deliver_rollup`.
- Hosts that copied the dummy comment hook should pass one idempotency key for the comment. Do not append the viewer id. The scope resolves viewers, including excluding the author.
- `creation_action` is checked once for the fan-out, with no single recipient in the Accessible context. An action that only allows the actor to notify themselves will refuse the fan-out.

## [0.15.0] - 2026-11-12

### Added
- Public API endpoints for the current actor's inbox, one notification, mark read/unread, archive/unarchive, and preferences. Hosts that load Recording Studio API get them from `RecordingStudioApi.register_endpoint` on every named API. MCP advertises those registered endpoints. This gem adds no MCP tools.
- Inbox index uses the HTML inbox scopes `Notification.for_recipient(...).active.visible_in_inbox.in_inbox` and `NotificationAuthorization.visible_notification?` under Accessible `:view_notifications`. Member actions call `Notification#mark_read!`, `#mark_unread!`, `#archive!`, and `#unarchive!` on a row the actor can see. Missing rows, archived rows, and `inbox: false` rows are 404. A row the actor cannot see is 403. HTML `clear_all` is not exposed over the API.
- Preference get and update use `Preference.for_recipient`, `Preference.set!`, and `Preference.set_cadence!` under `:manage_preferences`.

### Upgrade notes
- Bump to `0.15.0`. No migration. No new gemspec runtime dependency. `recording_studio_api` is a development/dummy pin (`v0.21.3`). Hosts that already load that gem get the endpoints. Hosts without it are unchanged.
- Dummy also pins Logs `v0.7.4`, Moveable `v4.1.1`, Icons `v0.2.0`, Redis `~> 5.3`, and keeps Admin `v2.5.1` plus Flatpack `v0.1.353` (API's floor is Flatpack `>= 0.1.341`).
- Authorization stays Accessible: `access_grant.authorize!` on the request root, then the existing named actions. `register_endpoint` on API `v0.21.3` has no `required_role`. Registration uses `defined?(::RecordingStudioApi)` and `configuration.each_api`. A second load skips only when the existing handler is this gem's. A foreign handler with the same name is left for Recording Studio API to reject. Handlers read `context.params.with_indifferent_access`.
- Inbox lists are offset-paged with `page` / `per_page`. Default and max page size are `NotificationsController::PER_PAGE` (25), the same cap as the HTML inbox. `notify` and `notify_each` stay host emit. UI, SGID unsubscribe, registries, jobs, and admin are unchanged. Per-notification `clear` is HTML-only.

## [0.14.11] - 2026-11-12

### Fixed
- Bell menu rows use Flatpack `style: :plain` and `divider: true`. The menu no longer ships a scoped style override. An unread title is semibold in `--surface-content-color`. Its note and time are semibold in `--surface-muted-content-color`. A read title, note, and time are regular weight in `--surface-muted-content-color`. An unread row draws the inbox red dot on the top-left of its icon. A rollup keeps the inbox count badge. The See all notifications footer stays.

### Upgrade notes
- Bump to `0.14.11`. No migration. Menu JSON keys are unchanged. `notify` and `notify_each` are unchanged.
- Hosts need `flat_pack` `>= 0.1.353`. The gemspec floor is `>= 0.1.353`, which still satisfies a host pin of `~> 0.1`.
- Rebuild Tailwind when the host compiles utility classes. The menu row classes live in the engine view and helpers. The install generator already adds those paths as `@source` globs. A host that scans them picks up `font-semibold`, `font-normal`, and the surface color utilities on the next build.

## [0.14.10] - 2026-11-11

### Added
- `NotificationsController#open` switches the current Root Switchable selection to the notification's `root_recording` before redirecting, when Root Switchable is loaded and that root is not already current. Same-root and rootless notifications do not switch. A refused or failed switch still redirects.

### Upgrade notes
- Bump to `0.14.10`. No migration. No host code change.
- Hosts that load Root Switchable get this on open (inbox and bell). Hosts without it are unchanged. There is no config toggle.

## [0.14.9] - 2026-11-05

### Changed
- Development Gemfile.lock now matches dummy on Rails `8.1.4.1`. Rack `3.2.8`, nokogiri `1.19.7`, loofah `2.25.3`, and rails-html-sanitizer `1.7.2` stay at the patched floors. Dummy lock was already on this set.

### Upgrade notes
- Bump to `0.14.9`. No migration. Hosts should use Rails `8.1.4.1` (or newer 8.1.x).

## [0.14.8] - 2026-11-04

### Added
- GitHub Actions Security workflow (bundler-audit, Brakeman, importmap audit) on the dummy app.

### Changed
- Development and dummy Gemfiles pin Recording Studio `v6.3.0`, Flatpack `v0.1.341`, Accessible `v0.24.0`, Metrics `v0.7.2`, and Trashable `v0.12.2`. Dummy-only pins: Notifications Email `v0.5.1`, Commentable `v0.7.0`, Root Switchable `v0.11.4`, Cache `v0.6.2`, Internationalization `v0.2.0`, Admin `v2.5.1`.
- Dummy lockfile: Rails `8.1.4.1`, Brakeman `8.1.0`, and patched `nokogiri`, `puma`, `rack`, `devise`, and `bcrypt` so bundler-audit and Brakeman `--ensure-latest` pass.
- Gemspec floors: `recording_studio` `>= 6.3.0`, `flat_pack` `>= 0.1.341`, `recording_studio_metrics` `>= 0.7.2`, `recording_studio_accessible` `~> 0.18`. Rails and ViewComponent constraints are unchanged.
- Inbox and unsubscribe controllers include `RecordingStudio::ControllerLayout` so a nil layout still falls through to core Default Layout.
- `NotificationsController#open` checks `UrlSafety.safe?` before `redirect_to` with `allow_other_host: true`. An unsafe stored URL falls back to the notification show path.
- Page headings pass raw text into `content_for`. Default Layout and Flatpack PageTitle escape once.
- One-click unsubscribe is the only request that skips CSRF. Other unsubscribe POSTs use `null_session` and the signed SGID.

### Removed
- `test/support/widen_recording_studio_requirement.rb`. Current sibling pins allow Recording Studio 6.3.0 without widening gemspec requirements. Dummy Root Switchable layout is a callable that returns `flat_pack_sidebar` (0.11.4 rejects the old `:application_layout` symbol).

### Upgrade notes
- Bump to `0.14.8`. No migration.
- Hosts need Recording Studio `>= 6.3.0` and Flatpack `>= 0.1.341`. Accessible must satisfy `~> 0.18` (ControllerAuth). Metrics must be `>= 0.7.2`.

## [0.14.7] - 2026-11-02

### Added
- `RecordingStudioNotifications.notification_url(notification)` returns the absolute open URL. It uses the same host options as `unsubscribe_url`: route `default_url_options` merged with the mailer `default_url_options`. The path is the engine `open` route under the mount, for example `https://example.com/notifications/notifications/:id/open` when the engine is mounted at `/notifications`. The mailer host must be listed in `allowed_url_hosts` or `UrlSafety` rejects the link. A missing host raises `ArgumentError` naming `config.action_mailer.default_url_options[:host]`.

### Upgrade notes
- Bump to `0.14.7`. No migration.
- Set `config.action_mailer.default_url_options[:host]` (the same host mailers already use). `routes.default_url_options[:host]` is used when the mailer host is blank. Add that host to `config.allowed_url_hosts` so `UrlSafety` accepts the link.

## [0.14.6] - 2026-11-02

### Changed
- `UrlSafety.safe?` now rejects any non-blank URL that contains a backslash (`\`), an ASCII control character (`\x00`–`\x1F` or `\x7F`, including tab and carriage return), a C1 control (`U+0080`–`U+009F`), or a Unicode line separator (`U+2028`, `U+2029`). `sanitize!` raises `ArgumentError` (`unsafe notification URL`) for the same strings. Rejected examples: `"/a\nb"`, `"/\\evil"`, `"\x00"`, `"/a\tb"`, `"/a\rb"`, `"/a\u0090b"`, and `"/a\u2028b"`. Percent-encoded controls in the path, query, or fragment are rejected after one decode, including `%0A`, `%0a`, and `%00`. Percent-encoded backslash `%5C` stays allowed. Blank values, including whitespace-only strings, stay safe. Relative paths and allowed http(s) hosts that do not contain those characters stay safe.

### Upgrade notes
- Bump to `0.14.6`. No migration.
- A notification `url` that contains `\`, a byte from `\x00` to `\x1F`, `\x7F`, `U+0080`–`U+009F`, `U+2028`, or `U+2029` is now rejected. So is a path, query, or fragment that decodes to one of those controls (`%0A`, `%00`). Percent-encoded `%5C` stays allowed. Blank URLs stay allowed.

## [0.14.5] - 2026-11-02

### Added
- `config.default_inbox_scope` chooses the inbox filter when the request does not send an allowlisted `inbox_scope`. The default is `"current_root"`. `"all"` lists every root. `Configuration#inbox_scope_for` returns `params[:inbox_scope]` when it is `"all"` or `"current_root"`, and the config value otherwise. The inbox, the bell menu, and group pages use that result.

### Upgrade notes
- Bump to `0.14.5`. No migration.
- Leave `default_inbox_scope` unset to keep the current-root inbox. Set it to `"all"` to list every root when the request omits `inbox_scope`. A request param of `all` or `current_root` overrides the config for that request. Any other param is ignored.
- `inbox_scope=all` still drops rows the viewer cannot see through the per-row `visible_notification?` check in Ruby. Moving that filter into SQL is a follow-up.

## [0.14.4] - 2026-11-02

### Added
- `Delivery#email_event_applied?(type)` and `Delivery#email_event_at(type)` for `opened`, `clicked`, `bounced`, `complained`, and `unsubscribed`. The predicate is true after the matching `mark_email_*!` timestamp is stored. `email_event_at` parses with `Time.zone.iso8601` and returns that time, or `nil` when it is absent or malformed. An unknown type raises `ArgumentError`. The predicate does not raise on a bad timestamp.

### Upgrade notes
- Bump to `0.14.4`. No migration. No host code change.
- Read `delivery.email_event_applied?(:opened)` and `delivery.email_event_at(:opened)` instead of the `email_opened_at` metadata key. The `mark_email_*!` writers are unchanged.

## [0.14.3] - 2026-11-02

### Added
- `NotificationTypeRegistry#register` accepts `channel_options:`. The hash is stored on `NotificationType#channel_options` with symbol keys, and the stored hashes are frozen. An omitted `channel_options` is `{}`. Unknown top-level register keys still raise `ArgumentError`. A `channel_options` key that is not in `available_channels` raises `ArgumentError` (a typo such as `:emial` fails).

### Upgrade notes
- Bump to `0.14.3`. No migration. No host code change.
- Pass per-channel settings as `channel_options: { email: { individual_mailer:, rollup_mailer: } }`. Read them with `channel_options.dig(:email, :individual_mailer)`. Existing registrations stay the same and return `{}`.

## [0.14.2] - 2026-10-28

### Changed
- README and INSTALLING no longer say Accessible `>= 0.20.0`. The gemspec still requires `recording_studio_accessible` with no version floor. Inbox, preference, and `creation_action` checks pass `controller:` into Accessible `authorized_action?`, which is ControllerAuth from Accessible `0.18`. Development and dummy Gemfiles still pin `v0.18.0`.

### Removed
- Gem-template leftovers: `bin/rename_gem`, `docs/recording_studio_notifications/RENAMING.md`, `test/rename_verification_test.rb`, dummy `hello_controller.js`, and nested `test/dummy/.github/workflows/ci.yml`. Copilot and Rails Architect notes name `RecordingStudioNotifications` instead of `GemTemplate`.

### Upgrade notes
- Bump to `0.14.2`. No migration. No host code change.
- Do not run `bin/rename_gem`. That script is gone.

## [0.14.1] - 2026-10-28

### Changed
- Read inbox rows use `text-(--surface-muted-content-color)` and `font-normal` on the title, the note, and the time. Unread rows keep `font-semibold` and `text-(--surface-content-color)` on the title. The note and the time stay muted. A rollup header with unread items uses `font-semibold` and `text-(--surface-content-color)` on the type label. A rollup header with `unread_count` at zero uses `font-normal` and `text-(--surface-muted-content-color)` on that label. Rollup child rows follow the same title rule as individual rows. The inbox view sets both colors in a style rule, so a host does not need a Tailwind rebuild for them.

### Upgrade notes
- Bump to `0.14.1`. No migration.
- Read notification titles and read rollup type labels render in `var(--surface-muted-content-color)`. Unread titles stay `var(--surface-content-color)` and semibold. No host markup change.

## [0.14.0] - 2026-10-26

### Changed
- Requires `recording_studio` `>= 6.1.0` and `flat_pack` `>= 0.1.315`. Development Gemfiles pin Recording Studio tag `v6.1.0`, Flatpack commit `1fcbafe94f8eb118f0a22182f63f5110fcc97a56` (`0.1.319`), and `view_component` `4.19.0` (`>= 4.14, < 5`).
- Inbox, notification, settings, and unsubscribe screens use `recording_studio_layout`. `config.layout` defaults to `nil`, which follows `RecordingStudio.configuration.layout` and then `"recording_studio/default_layout"`.
- Page titles come from `content_for :title` and `content_for :subtitle` through `notifications_page_heading`, so an apostrophe in a title stays an apostrophe. Back and close use `flat_pack_page_nav`. Show actions use `register_page_nav`. Inbox clear and settings stay in `recording_studio_page_nav_right` so clear-all can replace them.
- `FlatPack::Card` calls drop `style:`. Inbox cards keep `border: :strong`.
- The settings form fills the default layout width. It no longer sits in a centered `max-w-3xl` column.
- Settings categories and the first inbox group start expanded. Flatpack's accordion reads `dataset.flatPackAccordionOpen`, which does not see `data-flat-pack--accordion-open`, so `open: true` was closed on connect.
- The Frequency label for cadence `:individual` is Instant. French in the dummy app is Instantané. The stored key stays `individual`.
- Channel and Frequency fields no longer show help text under the control.
- Settings type rows leave 2.5rem (40px) above and below the divider between notification types. The last type in a category has no extra bottom padding. The spacing is a style rule in the settings view, so it does not depend on a host Tailwind rebuild.
- The inbox card spans 2 of 3 grid columns. It stays left-aligned at about two thirds of the width on a wide screen and full width below that.
- Unread inbox rows and rollup headers no longer use the active list background. The red unread mark stays. On an unread row, the title, the note, and the time are `font-semibold`. On a read row, all three are `font-normal`. A rollup header uses the same weights for its label, period, and time. The bell menu is Flatpack's notification dropdown, which uses one title weight for every row.
- Rollup unread counts sit on the top-left of the type icon. An individual unread row shows a larger red dot on the top-left of that icon. It no longer uses Flatpack's top-right `fp-red-dot`.
- Inbox rows and rollup headers use 1.5rem (24px) of padding on every side. The rule is in the inbox view, so it does not depend on a host Tailwind rebuild.

### Fixed
- Tailwind scans this gem's `app/helpers`, so the unread rollup badge classes in `NotificationsHelper` (`text-white`, `bg-red-600`, and the rest) are compiled. A views-only `@source` left the count in the inherited text color.

### Removed
- `app/views/layouts/recording_studio_notifications/blank.html.erb`.

### Upgrade notes
- Bump to `0.14.0`. No migration.
- Require Recording Studio `>= 6.1.0` and Flatpack `>= 0.1.315`. `view_component` must be `>= 4.14` and `< 5`.
- Set `RecordingStudioNotifications.configuration.layout` when these screens should not use the host's `RecordingStudio.configuration.layout`. `nil` falls through. `false` renders no layout. A callable must be `->(controller:) { ... }`.
- Remove `style:` from `FlatPack::Card::Component.new`. Use `border:`.
- Remove `anchor_href:` and `back_href:` from `FlatPack::PageNav::Component.new`. Pass them to `flat_pack_page_nav`.
- Do not render a second page title in the view body. The default layout already renders one `h1`.
- `"recording_studio/default_layout"` does not set `lang` or `dir`. Host layouts that call `recording_studio_locale_attributes` still do. Inbox, settings, notification, and unsubscribe use that default layout when `config.layout` is nil.
- Sibling gems that still cap `recording_studio` below 5 need the same gemspec widen used in `test/support/widen_recording_studio_requirement.rb` until those gems allow 6.1.0.
- Admin 2.4 still calls `recording_studio_page_nav` and, when `engine_layout` is not the default layout, renders page nav with removed Flatpack keywords. The dummy app defines that method and replaces `recording_studio_admin/shared/_page_nav` until Admin ships a Flatpack 0.1.315 nav.
- The dummy app pins Root Switchable `v0.10.0`. `v0.9.0` passes `anchor_label` to `PageNav` and raises on Flatpack 0.1.315. That 0.10 dropdown template still calls `button_attributes`, which Flatpack 0.1.319 removed, so the dummy renders the trigger with the current button.
- Frequency copy for `:individual` is Instant. Existing rows stay `individual`. No migration.
- Settings type rows have 2.5rem (40px) of space around the divider. The last type in a category has no extra bottom padding. No host markup change.
- Inbox overrides that still use `cols: 2` should use `cols: 3` and span the card 2 columns. Unread rows no longer take the active list background. On an unread row, the title, the note, and the time are semibold. On a read row, all three are regular weight. A rollup header follows the same rule for its label, period, and time. Row and rollup-header padding is 1.5rem (24px) on every side. Rollup unread counts and individual unread dots sit on the top-left of the type icon. Individual rows no longer use Flatpack's top-right `fp-red-dot`. No migration.
- Add a Tailwind `@source` for this gem's `app/helpers/**/*.rb` next to the views source (`app/{views,helpers}/**/*.{erb,rb}`), then run `bin/rails tailwindcss:build`. Re-running the install generator adds the helper line when it is missing. The unread count badge uses `text-white` from `NotificationsHelper`.
- No compatibility shim.

## [0.13.2] - 2026-10-27

### Changed
- Runtime dependency `recording_studio` is now `>= 4.2, < 7` so hosts and sibling gems on 6.x (including 6.1.0) can resolve this gem. 4.x and 5.x still match.

### Upgrade notes
- Bump to `0.13.2`. No migration. No host code change.

## [0.13.1] - 2026-10-22

### Changed
- Runtime dependency `recording_studio_metrics` is now `>= 0.3.0, < 1.0` (CI tested with 0.5.0). No code change.

### Upgrade notes
- Bump to `0.13.1`. No migration. No host code change.

## [0.13.0] - 2026-10-20

### Changed
- All notifications `Open notifications table` is a normal section link, not primary.
- Failed deliveries admin filters render inline. Group by (hour, day, week, month, year) sits after the date range and buckets the screen chart from the same filtered delivery rows the table uses.
- Failed deliveries Recipient shows the recipient email when the record responds to `email`. Otherwise it keeps the type and id fallback. The screen preloads `notification` and `recipient`.

### Upgrade notes
- Bump to `0.13.0`. No migration. No host code change.

## [0.12.1] - 2026-10-20

### Changed
- Runtime dependency `recording_studio_metrics` is now `>= 0.3.0, < 0.6`. Development and dummy Gemfiles pin GitHub tag `v0.5.0`. Failed-delivery charts still map `execute` rows to `{ x:, y: }` points; this gem does not call `RecordingStudioMetrics::Admin.chart_series`.

### Upgrade notes
- Bump to `0.12.1`. No migration.
- Hosts may stay on Metrics 0.3 or move to 0.5. Pin GitHub tag `v0.5.0` when you want 0.5.

## [0.12.0] - 2026-10-19

### Added
- Admin hub widget and screen for `notification_deliveries.failed_by_channel_over_time`. The compact chart on All notifications links to a site-scoped screen. The screen lists stored failed `Delivery` rows (time, recipient, channel, error) with date-range, channel, and kind filters. The chart still reads `RecordingStudioMetrics.execute` with `group_by=channel`. Admin stays optional.

### Fixed
- Failed-deliveries widget and screen charts send `{ x:, y: }` points (numeric `y`) so ApexCharts can draw. Tuple `[date, value]` points had string dates coerced to numbers, so every point landed at x=0.

### Upgrade notes
- Bump to `0.12.0`. No migration. No host code change when Admin is already mounted and `all_notifications` is enabled.
- Hosts without `recording_studio_admin` are unchanged. The gem still does not depend on that gem.
- Site-scoped Admin cards need `site_admin_recording_resolver` to return the same recording as `access_recording_resolver`.

## [0.11.0] - 2026-10-19

### Changed
- Requires `flat_pack` `~> 0.1.254`. Development and dummy Gemfiles pin tag `v0.1.254`.
- The inbox card uses `style: :default` and `border: :strong`. That is the 0.1.237 colour-style API for the old outlined card (surface fill, 2px border).

### Upgrade notes
- Bump to `0.11.0`. No migration.
- Hosts on this version need Flatpack `~> 0.1.254` (git tag `v0.1.254`), Accessible `>= 0.20.0`, and Admin `>= 2.4.0`.
- Move a host card that still uses `style: :outlined` to `style: :default, border: :strong`.
- No compatibility shim.

## [0.10.0] - 2026-10-17

### Added
- `inbox` on notifications (boolean, default `true`). Register a type with `inbox:`, or pass `inbox:` to `notify`, to keep the row and its non-in-app deliveries out of the inbox. `inbox: false` skips the `:in_app` delivery. Index, menu, group page, unread count, and clear-all use the `in_inbox` scope. `show` and the other member actions return 404 for a hidden row. `open` still marks it read and redirects. Admin and the sent and read-vs-unread metrics still count it. A retry with the same idempotency key keeps the first `inbox` flag.
- Public unsubscribe. `RecordingStudioNotifications.unsubscribe_url` and `list_unsubscribe_headers` build an absolute signed link whose purpose is that notification type and channel. GET confirms and writes nothing. The form POST turns the optional channel off and redirects to the done page. A POST body of `List-Unsubscribe=One-Click` turns it off and returns 200. Tokens expire after `unsubscribe_expires_in` (default 1 year).
- `Delivery#mark_email_unsubscribed!(at:)`, `mark_email_bounced!(at:)`, `mark_email_opened!(at:)`, `mark_email_clicked!(at:)`, and `mark_email_complained!(at:)`. Each stores its timestamp in delivery metadata. Unsubscribe also turns that type's email preference off. A bounce does not change delivery status.

### Upgrade notes
- Bump to `0.10.0`.
- Run `bin/rails generate recording_studio_notifications:migrations` and `bin/rails db:migrate`. The new migration adds `inbox` (boolean, null false, default true). Existing rows stay in the inbox.
- `notify` and notification type registration accept `inbox:`. `inbox: false` with a required `:in_app` channel raises `ArgumentError` and writes nothing.
- Hosts that put the unsubscribe URL in mail set `default_url_options` (the same host mailers already need) so the link is absolute.
- No compatibility shim.

## [0.9.1] - 2026-10-17

Test and repo cleanup. Notification behavior is unchanged.

### Changed
- Gem and dummy suites now collate SimpleCov, tracking `app/` and `lib/`. `rake test:all` prints that combined result. `coverage/` and `test/dummy/coverage/` are no longer committed.

### Removed
- Stale template notes: `MIGRATION_NOTES.md`, `UPDATE_SUMMARY.md`, and `docs/recording_studio_notifications/GEM_TEMPLATE_README.md`, `PRIVATE_GEMS.md`, and `SERVICES.md`.

### Upgrade notes
- Bump to `0.9.1`. No migration. No host changes.

## [0.9.0] - 2026-10-16

### Added
- Optional `visible_to:` on `NotificationTypeRegistry.register`. Pass a proc that receives the settings recipient, or omit it (`nil`) so every recipient sees the type. The settings page and preference writes use the same filter.
- Default Accessible `:view` action. When the host has not defined `:view`, the engine registers it and checks `RecordingStudioAccessible.authorized?(actor:, recording:, role: :view)`. Host-defined `:view` is left alone.

### Changed
- Pin `recording_studio_metrics` to `>= 0.3.0, < 0.4` so Metrics 0.3 discovery (`catalog_metadata`, `DiscoveryHandler`) stays on this major. This gem still does not call `RecordingStudioMetrics::Api.register!`. The host registers those endpoints once.
- `notify` with no selected channels returns `nil` and does not raise. A type with `required_channels: []` can be saved with None. Delivery then sends nothing.

### Upgrade notes
- Bump to `0.9.0`. No migration.
- Hosts that already define Accessible `:view` keep that policy.
- Hosts that never defined `:view` now show root-scoped notifications when the recipient has a view role on that root.
- Rescue of `ArgumentError` for an empty channel list is no longer needed. `notify` returns `nil`.
- Register staff-only kinds with `visible_to:` if members should not see them on settings.

## [0.8.0] - 2026-10-14

### Added
- `notification_deliveries.failed_by_channel_over_time` (timeseries, unit `count`): failed deliveries by `updated_at`, with `from` / `to` / `interval` and `group_by=channel`. Same site scope, `:operations` exposure and AdminRoot `:view` check as the other delivery metrics. No migration.

### Changed
- Requires `recording_studio_metrics` `>= 0.3.0, < 0.4`; development and dummy Gemfiles pin tag `v0.3.1`.

## [0.7.0] - 2026-10-13

Non-view Notifications copy joins customer and Admin chrome under
`recording_studio.notifications.*` so hosts can translate flashes, badge
overflow, and Admin chrome. English output stays the same as 0.6.0.

### Added

* English Rails I18n key for inbox badge overflow
  (`recording_studio.notifications.inbox.overflow`)
* Always-loaded dummy host override for the rarely shown
  `settings.required_channel_tooltip` key (boot-order guard)
* Locale regression: every `lib/**/*.rb` file must not mention
  `i18n.load_path` / `I18n.load_path`

### Changed

* Notification, Preference, and Delivery validation `errors.add` sites keep
  main’s English literals so DeliveryJob / RollupDeliveryJob `mark_failed!`
  still persists that exact English in `error_message` under any locale and
  when a host overrides English keys
* Group unread badge overflow (`9+`) resolves through `Copy.t` with English
  `default:`
* Controller flashes, settings help text, Admin chrome, and inbox grouping
  headings pass English `default:` on every `Copy.t` lookup
* Unit tests seed gem English via `store_translations` instead of appending
  `config/locales/en.yml` to `I18n.load_path`

### Upgrade notes

* Bump to `0.7.0`. No migration
* English hosts need no change. Copy new `inbox.overflow` into the host locale
  file when translating. Model validation messages are not I18n keys
* Hosts override by defining the same nested keys in their own `config/locales`
* Admin table column headers stay literal English. Dead
  `admin.all_notifications.columns.*` keys remain for host custom screens
* Accessible action labels and Metrics titles stay English at registration
* Do not add `RecordingStudio_Internationalization` as a dependency of this
  engine

## [0.6.0] - 2026-10-09

Site-wide Notifications metrics register with Recording Studio Metrics for the operations API.

### Added
- `RecordingStudioNotifications::Metrics.register!` registers `:notifications` and
  `:notification_deliveries` (`blast_radius: :site`) with RecordingStudioMetrics.
  Notifications: `notifications.sent_over_time` (`created_at`),
  `notifications.by_type` (`notification_type`), `notifications.read_vs_unread`
  (custom breakdown via `Notification.read` / `Notification.unread`).
  Deliveries: `notification_deliveries.by_status`, `notification_deliveries.by_channel`.
  Each metric is exposed on `:operations` only.
  `api_authorize` uses `RecordingStudioNotifications::Api::Access.can_view?`
  (AdminRoot `:view`, the same Accessible check Admin screens use).
  The admin root comes from `site_admin_recording_resolver`, then
  `access_recording_resolver`. If that resolver raises or returns nothing,
  the request is denied.
- Runtime dependency `recording_studio_metrics` `~> 0.2` (GitHub tag `v0.2.0`).

### Upgrade notes
- Bump to `0.6.0`. No migration.
- Add `recording_studio_metrics` at tag `v0.2.0`.
- This gem does not call `RecordingStudioMetrics::Api.register!`. When
  RecordingStudio API is present, the host registers Metrics endpoints once:

```ruby
RecordingStudioMetrics::Api.register!(api: :operations)
```

## [0.5.0] - 2026-10-09

Staff Admin chrome for All notifications joins the customer screens under
`recording_studio.notifications.*` so hosts can translate it.

### Added

* English Rails I18n keys for Admin All notifications screen and section
  (`recording_studio.notifications.admin.all_notifications.*` in
  `config/locales/en.yml`)

### Changed

* Admin screen/section title, subtitle, summary label, open-table link, and
  scope/status/empty-actor cell labels resolve through `Copy.t` (English
  output unchanged)
* Admin table column headers stay literal English (Admin DSL stores them as
  strings at class load; matching keys ship in `en.yml` for host overrides via
  a custom screen)

### Upgrade notes

* Bump to **0.5.0** (minor: hosts can translate Admin All notifications chrome).
  No migration
* English screens stay the same. Copy `recording_studio.notifications.admin.*`
  into the host locale file to override or add another language
* Customer menu/inbox/settings keys from **0.4.0** are unchanged
* Accessible action labels (`View notifications`, `Manage notification
  preferences`) stay English
* Do not add `RecordingStudio_Internationalization` as a dependency of this
  engine

## [0.4.0] - 2026-10-08

Customer-facing notifications copy now lives under `recording_studio.notifications.*` so hosts can translate the menu, inbox, settings, and flashes.

### Added
- Engine ships English only in `config/locales/en.yml`
- Nested keys: `t("recording_studio.notifications.menu.title")` (not a top-level `recording_studio_notifications:` namespace)
- Dummy hosts English and French via Recording Studio Internationalization, with a compact language selector in the top nav

### Upgrade notes
- Bump to **0.4.0** (minor: hosts can translate customer notification screens). No migration
- English screens stay the same. Component arguments that already accept custom text (`bell_label`, `empty_text` on the menu) still win, including `nil`
- To offer another language, copy `recording_studio.notifications.*` from `config/locales/en.yml` into the host (`config/locales/<locale>.yml`) and list that locale in `config.i18n.available_locales`. Dummy `test/dummy/config/locales/fr.yml` is a complete starting point
- Do not add `RecordingStudio_Internationalization` as a gem dependency of this engine. Use plain Rails I18n. Internationalization is a host (and dummy) concern
- Notification titles and bodies stored in the database are data written by other gems or people. This gem does not translate them
- Staff Admin screens (All notifications table) stay English

### Changed
- Development and dummy Gemfiles pin Recording Studio to GitHub tag `v4.2.2` (was `recording_studio/v3.0.0`).
- Gemspec requires `recording_studio`, `~> 4.2`.
- Companion pins required so Bundler can resolve Recording Studio 4.2: Accessible `v0.11.1`, Admin `v2.0.2`, Commentable `v0.3.1`, Root Switchable `v0.5.1`, notifications email `v0.3.2`, and dummy FlatPack `v0.1.129` (Admin 2.x floor).
- Development and dummy Gemfiles pin Accessible to GitHub tag `v0.11.1` (was `v0.10.1`).
- Dummy app copies Accessible 0.8–0.11 migrations: `depends_on_recording_id`, access invitations, and string `role`.
- Dummy seeds grant access through `bootstrap_owner_access!` and `grant_access` (Accessible 0.11 treats `RecordingStudio::Access` as readonly).

### Upgrade notes
- Point host and dummy Gemfiles at Recording Studio `v4.2.2` and Accessible `v0.11.1` (or newer with `recording_studio ~> 4.2`). Accessible `0.11` stores roles as strings and ships a migration; run `bin/rails generate recording_studio_accessible:migrations` then `bin/rails db:migrate` in hosts that use Accessible.
- Dummy hosts that use Admin 2.x need FlatPack `>= 0.1.129`.
- Dummy and host grants must use Accessible public services. Do not `update!` / `create!` `RecordingStudio::Access` rows.

## [0.3.2] - 2026-09-18

### Changed
- Inbox Clear all and Settings are FlatPack default buttons instead of text links.
- Inbox list sits in a FlatPack outlined card inside a 2-column grid so it has a border and does not span the full desktop width.
- Dummy seeds mix mentions, approvals, page comments, new pages, workspace changes, and system announcements, with both read and unread rows and distinct icons.

### Fixed
- Dummy Tailwind `@source` globs now include Cloud Agent gem installs under `/usr/local/lib/ruby/gems`, so FlatPack utilities compile.
- Dummy `application` and `admin` layouts always include `tailwind.css` and drop the leftover `mt-28` scaffold wrapper.
- Inbox card body uses FlatPack default padding (`:md`) so unread row shading no longer sits flush against the outlined border.

### Upgrade notes
- If you overrode `app/views/recording_studio_notifications/notifications/_title.html.erb`, switch Clear all and Settings to `FlatPack::Button::Component` with `style: :default`.
- If you overrode the inbox index template, wrap the list in `FlatPack::Grid::Component` (`cols: 2`) around `FlatPack::Card::Component` (`style: :outlined`) and keep the card body's default padding. Do not pass `padding: :none` on the filled list, and do not keep the old `max-w-3xl` / `max-w-5xl` width wrapper on the list.
- Dummy/host Tailwind configs that only scan `vendor/bundle` and `/usr/local/bundle` should also scan `Bundler.bundle_path` (Cloud Agents: `/usr/local/lib/ruby/gems/*/bundler/gems`; GitHub Actions Ruby: `/opt/hostedtoolcache/Ruby/*/x64/lib/ruby/gems/*/bundler/gems`), then run `bin/rails tailwindcss:build`.

## [0.3.1] - 2026-09-02

Cloud Agent install no longer fails a warm environment rebuild. Skills still
fetch at Build.

### Added
- Cloud Agent boot files: `.cursor/install.sh`, `.cursor/fetch-skills.sh`,
  `.cursor/start.sh`, and `.cursor/environment.json`. Builds fetch the skill
  pack instead of a vendored copy.

### Fixed
- `.cursor/install.sh` skips apt, ruby-build, db:prepare, and tailwind when
  Ruby, bundle, and Postgres are already usable. A skippable provision
  failure no longer fails the Build. Fetch-skills always runs last.

### Upgrade notes
- No host or schema changes. Rebuild the Cloud Agent environment with Draft
  off so Build loads the pack.

## [0.3.0] - 2026-09-01

### Added
- Delivery payload resolver API: `register_delivery_payload_resolver` and `delivery_payload_for`. Resolved output is transient and is never persisted on the notification or delivery.
- Optional `available_for?(recipient:, notification: nil, delivery: nil)` on channel adapters. Inapplicable optional channels are skipped; inapplicable required channels raise.

### Changed
- README adapter docs now describe `available_for?` and delivery payload resolvers for sensitive content such as OTP codes.

### Upgrade notes
- Adapters may implement `available_for?(recipient:, notification: nil, delivery: nil)`. Optional channels are skipped when not applicable; required channels that are not applicable raise an error.
- Sensitive content (for example OTP codes) must not be stored in persisted `title`, `body`, or `metadata`. Register a delivery payload resolver instead; email and push adapters should call `delivery_payload_for` at send time. Notification types without a resolver continue to use the stored `title`, `body`, and `url`.

## [0.2.6] - 2026-08-31

### Fixed
- Required channel pills on notification settings no longer show "(required)" or a remove control; hovering shows a tooltip explaining the channel cannot be removed.
- Required channels no longer appear in the notification settings channel dropdown list; they stay visible as non-removable pills in the select. When a type has no optional channels the whole channel select is disabled rather than hidden.
- Corrected Tailwind `@source` paths for `app/assets/tailwind/application.css` so they resolve from Rails.root (`../../../vendor/bundle/...`) and match git-gem folder names (`flatpack-*`, `recording_studio_notifications-*`).
- Updated the dummy app Tailwind sources so FlatPack components and Recording Studio gem views are scanned during `tailwindcss:build`.

### Changed
- Installed `recording_studio_notifications_email` in the dummy app and exposed `email` as an optional channel on its notification types.

### Upgrade notes
- If your host Tailwind entry still uses the old install-generator lines (`../../vendor/bundle/**/flatpack/...` or `**/recording_studio_notifications/...` without a `-*` suffix), replace them with the paths from `rails generate recording_studio_notifications:install` (or the README), then run `bin/rails tailwindcss:build`.
- Prefer `bundle config set --local path vendor/bundle` (or an equivalent Bundler path that the `@source` globs cover) so Tailwind can see gem templates.

## [0.2.5] - 2026-07-24

### Fixed
- Removed grouped notification accordion border bleed in FlatPack versions that render item border wrappers at deeper selector depth.
- Finalized dummy seeded cadence rollups during seeding so grouped in-app notifications are immediately visible in demo inbox/menu views.

## [0.2.4] - 2026-07-21

### Fixed
- Deferred grouped cadence delivery for all channels, including `:in_app`, when rollups are enabled.
- Hid pending in-app rollup notifications from inbox/menu until the cadence period closes and rollup delivery completes.
- Removed persistent accordion item borders in grouped notification rows to keep list styling consistent.

### Changed
- Updated cadence docs and dummy app cadence coverage to reflect deferred in-app rollup behavior.

## [0.2.3] - 2026-07-17

### Fixed
- Scoped notification menu and /notifications inbox visibility to the current root plus rootless notifications, excluding notifications from other workspace roots.

## [0.2.2] - 2026-07-17

### Fixed
- Restored async notification-menu polling by correcting namespaced Stimulus data attribute keys in the menu helper.

## [0.2.1] - 2026-07-17

### Changed
- Updated FlatPack to `v0.1.127`.
- Removed the extra content padding from grouped notification accordions.

## [0.2.0] - 2026-07-15

### Added
- A cleared notification state and a Clear all action for unread inbox items.
- Unread notification counts on inbox groups.

### Changed
- Notification settings now group types by category and present channel and frequency controls side by side.
- Required channels and required cadences are shown as disabled controls with their selected values visible.

### Removed
- The abandoned notification cadence and digest implementation, including its database tables, scheduler, settings, seed data, and documentation. Notifications now use the standard immediate delivery path.

## [0.1.1] - 2026-04-28

### Changed
- Bumped the dummy app FlatPack dependency from `0.1.2` to `0.1.33` and pinned it by tag in `test/dummy/Gemfile`

## [0.1.0] - 2025-12-04

### Added
- Initial release
- Rails mountable engine structure
- PostgreSQL with UUID primary keys support
- TailwindCSS v4 integration
- GitHub Codespaces devcontainer configuration
- Docker Compose setup with PostgreSQL and Redis
- Install generator for host applications
- Comprehensive README and documentation
- Basic test suite with Minitest

[Unreleased]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.33.0...HEAD
[0.33.0]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.32.2...v0.33.0
[0.32.2]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.32.1...v0.32.2
[0.32.1]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.32.0...v0.32.1
[0.32.0]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.31.0...v0.32.0
[0.31.0]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.30.0...v0.31.0
[0.30.0]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.29.0...v0.30.0
[0.29.0]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.28.0...v0.29.0
[0.28.0]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.27.5...v0.28.0
[0.27.5]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.27.4...v0.27.5
[0.27.4]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.27.3...v0.27.4
[0.27.3]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.27.2...v0.27.3
[0.27.2]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.27.1...v0.27.2
[0.27.1]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.27.0...v0.27.1
[0.27.0]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.26.4...v0.27.0
[0.26.4]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.26.3...v0.26.4
[0.26.3]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.26.2...v0.26.3
[0.26.2]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.26.1...v0.26.2
[0.26.1]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.26.0...v0.26.1
[0.22.4]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.22.3...v0.22.4
[0.22.3]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.22.2...v0.22.3
[0.22.2]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.22.1...v0.22.2
[0.22.1]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.22.0...v0.22.1
[0.22.0]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.21.2...v0.22.0
[0.21.2]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.21.1...v0.21.2
[0.21.1]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.21.0...v0.21.1
[0.21.0]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.20.0...v0.21.0
[0.20.0]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.19.5...v0.20.0
[0.19.5]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.19.4...v0.19.5
[0.19.4]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.19.3...v0.19.4
[0.19.3]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.19.2...v0.19.3
[0.19.2]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.19.1...v0.19.2
[0.19.1]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.19.0...v0.19.1
[0.19.0]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.18.1...v0.19.0
[0.18.1]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.18.0...v0.18.1
[0.18.0]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.17.0...v0.18.0
[0.17.0]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.16.1...v0.17.0
[0.16.1]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.16.0...v0.16.1
[0.16.0]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.15.0...v0.16.0
[0.15.0]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.14.11...v0.15.0
[0.14.11]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.14.10...v0.14.11
[0.14.10]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.14.9...v0.14.10
[0.14.9]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.14.8...v0.14.9
[0.14.8]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.14.7...v0.14.8
[0.14.7]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.14.6...v0.14.7
[0.14.6]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.14.5...v0.14.6
[0.14.5]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.14.4...v0.14.5
[0.14.4]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.14.3...v0.14.4
[0.14.3]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.14.2...v0.14.3
[0.14.2]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.14.1...v0.14.2
[0.14.1]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.14.0...v0.14.1
[0.14.0]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.13.2...v0.14.0
[0.13.2]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.13.1...v0.13.2
[0.13.1]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.13.0...v0.13.1
[0.13.0]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.12.1...v0.13.0
[0.12.1]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.12.0...v0.12.1
[0.12.0]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.11.0...v0.12.0
[0.11.0]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.10.0...v0.11.0
[0.7.0]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.6.0...v0.7.0
[0.6.0]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.5.0...v0.6.0
[0.5.0]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.4.0...v0.5.0
[0.4.0]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.3.6...v0.4.0
[0.3.2]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.3.1...v0.3.2
[0.3.1]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.3.0...v0.3.1
[0.3.0]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.2.6...v0.3.0
[0.2.6]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.2.5...v0.2.6
[0.2.5]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.2.4...v0.2.5
[0.2.4]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.2.3...v0.2.4
[0.2.3]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.2.2...v0.2.3
[0.2.2]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.2.1...v0.2.2
[0.2.1]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.2.0...v0.2.1
[0.2.0]: https://github.com/bowerbird-app/recording_studio_notifications/compare/v0.1.1...v0.2.0
[0.1.1]: https://github.com/bowerbird-app/recording_studio_notifications/releases/tag/v0.1.1
[0.1.0]: https://github.com/bowerbird-app/recording_studio_notifications/releases/tag/v0.1.0
