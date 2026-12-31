> **Architecture Documentation**
> *   **Canonical Source:** [bowerbird-app/recording_studio_notifications](https://github.com/bowerbird-app/recording_studio_notifications/tree/main/docs/recording_studio_notifications)
> *   **Last Updated:** December 31, 2026
>
> *Maintainers: Please update the date above when modifying this file.*

---

# Installing in a Host Application

This guide explains how to install the RecordingStudioNotifications engine in your Rails application.

---

## Prerequisites

- Rails 8.1+ application
- PostgreSQL (recommended for UUID compatibility)
- `recording_studio` `>= 7.1, < 8.0` (development pin `~> 7.17`, GitHub tag `v7.17.0`). `root_recording_for` only finds a root. Create one with `RecordingStudio.create_root_recording!(recordable, actor:)`. Set `config.authorize_write`. A new root is authorized with `root_recording` nil. Hosts MUST run the Recording Studio 7.4, 7.5, and 7.7 migrations (`add_recording_studio_recordings_root_type_creation_index`, `enforce_recording_studio_recording_root_invariant`, and `replace_recording_studio_recordings_root_index`) if they have not. The dummy app does not copy those migrations.
- `flat_pack` `>= 0.2.33`. Development pins `~> 0.5`, GitHub tag `v0.5.42`. Icons are server-rendered. Hosts on Flatpack 0.2 remove the manual `flat_pack/heroicons` importmap pin and any `flat-pack--icon` controller registration. The bell menu uses `style: :plain` and `divider: true`. The frequency select on a notification type edit page opens in the browser top layer. Rebuild Tailwind after moving to `0.2.33` so `inset-auto` is generated, and reload Flatpack JavaScript.
- `view_component` `>= 4.14, < 5` (development pins `~> 4.19`)
- Accessible: gemspec `>= 0.44.0, < 1.0`. Inbox, preference, and `creation_action` checks pass `controller:` to `authorized_action?`. Development and dummy Gemfiles pin `~> 0.71` / `v0.71.0`. The inbox filters roots with `authorized_root_recording_ids(actor:, role: :view)`. Dummy Admin `~> 2.35` / `v2.35.0` and Orderable `~> 0.13` / `v0.13.0`. Dummy pins Recording Studio API `~> 1.34` / `v1.34.0` (plus Logs `~> 0.10` / `v0.10.0`, Moveable `~> 6.2` / `v6.2.0`, Icons `~> 0.6` / `v0.6.0`, and Redis) so inbox endpoints can be exercised. The notifications gemspec requires `recording_studio_api` `>= 1.1, < 2.0`. API 1.34 requires Recording Studio `>= 7.7.0`, Accessible `>= 0.50.0`, Logs `>= 0.8.0, < 2.0`, Moveable `>= 5.0, < 7.0`, Metrics `>= 0.9.0`, and Trashable `>= 0.17.0`. Hosts on API `>= 1.26` set `config.root_type` and drop `api_management_authorization_required`. Metrics gemspec is `>= 0.9.0, < 1.0`. Development pins Metrics `~> 0.12` / `v0.12.0` and Trashable `~> 1.4` / `v1.4.0`. Hosts on API 1.21 need `config/recording_studio_api.yml` and `add_owner_to_recording_studio_api_api_clients`.
- A card drops `style:` and sets `border:` (`border: :strong` on an inbox card, `border: :default` otherwise)
- TailwindCSS (optional, for styling engine views)

---

## Installation Steps

### 1. Add the Gem

Add to your `Gemfile`:

```ruby
# From GitHub
gem "recording_studio_notifications", github: "bowerbird-app/recording_studio_notifications"

# Or from a local path (for development)
gem "recording_studio_notifications", path: "../recording_studio_notifications"

# Or from RubyGems (after publishing)
gem "recording_studio_notifications"
gem "recording_studio", "~> 7.17", github: "bowerbird-app/RecordingStudio", tag: "v7.17.0"
gem "flat_pack", "~> 0.5", github: "bowerbird-app/flatpack", tag: "v0.5.42"
```

### 2. Install Dependencies

```bash
bundle install
```

### 3. Run the Install Generator

```bash
rails generate recording_studio_notifications:install
```

This will:
1. **Mount the engine** at `/recording_studio_notifications` in your `config/routes.rb`
2. **Create a configuration initializer** at `config/initializers/recording_studio_notifications.rb`
3. **Optionally create `config/recording_studio_notifications.yml`** for environment-specific settings
4. **Configure Tailwind** to include engine and FlatPack sources (if Tailwind is detected)
5. **Display post-installation instructions**

---

## What the Generator Does

### Routes

Adds this line to `config/routes.rb`:

```ruby
mount RecordingStudioNotifications::Engine, at: "/recording_studio_notifications"
```

### Configuration

Creates `config/initializers/recording_studio_notifications.rb`:

```ruby
RecordingStudioNotifications.configure do |config|
  # config.actor_resolver = -> { Current.actor }
  # config.current_root_resolver = ->(controller:) { controller.send(:current_root_recording) if controller.respond_to?(:current_root_recording, true) }
  # config.allowed_url_hosts = [Rails.application.routes.default_url_options[:host]].compact
  # config.polling_interval_seconds = 60

  config.notification_types.register(
    :generic,
    label_key: "recording_studio.notifications.types.generic.label",
    description_key: "recording_studio.notifications.types.generic.description",
    icon: :bell,
    default_channels: [:in_app],
    available_channels: [:in_app],
    scope: :optional_root
  )
end
```

See [CONFIGURATION.md](CONFIGURATION.md) for all options.

### Tailwind CSS

If your app uses Tailwind, the generator adds `@source` directives to include engine views, engine helpers, and FlatPack components:

```css
@source "../../../vendor/bundle/ruby/*/bundler/gems/recording_studio_notifications-*/app/views/**/*.erb";
@source "../../../vendor/bundle/ruby/*/bundler/gems/recording_studio_notifications-*/app/helpers/**/*.rb";
@source "../../../vendor/bundle/ruby/*/bundler/gems/flatpack-*/app/components/**/*.{rb,erb}";
```

This ensures Tailwind scans the engine's templates and helper class strings during CSS compilation. The unread count badge classes live in `NotificationsHelper`, so a views-only scan misses `text-white`.

---

## Manual Installation

If you prefer not to use the generator:

### Mount the Engine

Add to `config/routes.rb`:

```ruby
Rails.application.routes.draw do
  mount RecordingStudioNotifications::Engine, at: "/recording_studio_notifications"
  # ... your other routes
end
```

### Add Configuration (Optional)

Create `config/initializers/recording_studio_notifications.rb`:

```ruby
RecordingStudioNotifications.configure do |config|
  config.actor_resolver = -> { Current.actor }
  config.current_root_resolver = ->(controller:) { controller.send(:current_root_recording) }
  config.allowed_url_hosts = [Rails.application.routes.default_url_options[:host]].compact
  config.default_channels = [:in_app]
  config.polling_interval_seconds = 60
end
```

### Configure Tailwind (If Using)

Add to your `app/assets/tailwind/application.css`:

```css
@source "../../../vendor/bundle/ruby/*/bundler/gems/recording_studio_notifications-*/app/views/**/*.erb";
@source "../../../vendor/bundle/ruby/*/bundler/gems/recording_studio_notifications-*/app/helpers/**/*.rb";
@source "../../../vendor/bundle/ruby/*/bundler/gems/flatpack-*/app/components/**/*.{rb,erb}";
```

Then rebuild:

```bash
bin/rails tailwindcss:build
```

---

## Verifying Installation

1. Start your Rails server:
   ```bash
   bin/rails server
   ```

2. Visit the mounted engine root:
   ```
   http://localhost:3000/recording_studio_notifications
   ```

You should reach the mounted engine root route. In this template repository that route renders the engine home page; downstream addons may wire the mount path differently.

3. If the engine ships migrations, install and run them from the host app:
  ```bash
  rails generate recording_studio_notifications:migrations
  bin/rails db:migrate
  ```

---

## Customizing the Mount Path

Change the mount path in `config/routes.rb`:

```ruby
# Mount at root
mount RecordingStudioNotifications::Engine, at: "/"

# Mount at a custom path
mount RecordingStudioNotifications::Engine, at: "/my-engine"

# Mount with constraints
mount RecordingStudioNotifications::Engine, at: "/recording_studio_notifications", constraints: { subdomain: "api" }
```

---

## Accessing Engine Routes

From your host app views:

```erb
<%= link_to "Visit Engine", recording_studio_notifications.root_path %>
```

From controllers:

```ruby
redirect_to recording_studio_notifications.root_path
```

The `recording_studio_notifications` helper provides access to all engine routes.

## RecordingStudio Host-App Check

This template's dummy app uses RecordingStudio `v4.4.0`. Keep
`config.require_recordable_declarations = true`, declare every configured recordable with
`recording_studio_recordable(...)`, and create roots with `RecordingStudio.create_root_recording!(recordable, actor:)`. `root_recording_for` only finds an existing root.
Child recordings must be created with an explicit `parent_recording`.

---

## Demo Surface

The engine does not ship a browser landing page. Use the dummy app home page as the template demo surface when you want a visible example of the addon experience.

If you want a branded landing page in a host app, create one in your application and route to it separately from the mounted engine.

---

## Troubleshooting

| Issue | Solution |
|-------|----------|
| Route not found | Ensure engine is mounted in `config/routes.rb`. |
| Styles missing | Run `bin/rails tailwindcss:build` after adding `@source`. |
| Generator fails | Check that the gem is installed: `bundle show recording_studio_notifications`. |
| Configuration not applied | Ensure initializer runs after engine loads. |

---

## Uninstalling

1. Remove the mount line from `config/routes.rb`
2. Delete `config/initializers/recording_studio_notifications.rb`
3. Remove the gem from `Gemfile`
4. Run `bundle install`
5. Remove the `@source` line from your Tailwind config

---

## Related Documentation

- [Configuration Guide](CONFIGURATION.md) – All configuration options
- [CSS and JS Assets Architecture](CSS_JS_ASSETS_ARCHITECTURE.md) – How Tailwind and asset scanning are wired

---

Happy integrating!
