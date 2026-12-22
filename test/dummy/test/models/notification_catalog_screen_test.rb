# frozen_string_literal: true

require "test_helper"
require "recording_studio_notifications/test_helpers"

class NotificationCatalogScreenTest < ActiveSupport::TestCase
  include RecordingStudioNotifications::TestHelpers

  Screen = RecordingStudioNotifications::Admin::NotificationCatalogScreen
  PRODUCT_TYPES = %i[generic workspace_change system_announcement page_comment page_created mention approval_requested].freeze

  setup do
    RecordingStudioNotifications.notification_types.register(
      :catalog_fallback,
      title_key: "dummy.notifications.literal.title",
      body_key: "dummy.notifications.literal.sentence",
      trigger_key: "recording_studio.notifications.types.generic.trigger",
      params: %i[text],
      sample_params: { text: "Sample" },

      label_key: "dummy.notifications.types.catalog_fallback.label",
      scope: :global,
      default_channels: [:in_app],
      available_channels: [:in_app]
    )
    @recipient = User.create!(
      email: "catalog-#{SecureRandom.uuid}@example.test",
      password: "Password123!",
      password_confirmation: "Password123!"
    )
  end

  test "lists every registered type and offers no row actions" do
    keys = Screen.rows.map { |row| row.type.key }

    assert_equal RecordingStudioNotifications.notification_types.keys, keys
    PRODUCT_TYPES.each do |key|
      assert_includes keys, key
    end
    assert_empty Screen.table.actions
    assert_equal "recording_studio_notifications_notification_catalog", Screen.key
    assert_equal Screen, RecordingStudioAdmin.screen_for(Screen.key)
  end

  test "declared keys render the sample text in English" do
    comment = render_without_sending(:page_comment, context)

    assert_equal "Page comment", comment.fetch(:type)
    assert_equal "User", comment.fetch(:audience)
    assert_equal "Sent when someone comments on a page you can see.", comment.fetch(:trigger)
    assert_equal "Ada commented on Getting Started", comment.fetch(:title)
    assert_equal "Ada wrote: Can we add a screenshot here?", comment.fetch(:body)
    assert_equal "Default: In app. Required: None.", comment.fetch(:channels)
    assert_equal "Default: Daily. Allowed: Instant, Daily, Weekly, Monthly.", comment.fetch(:cadence)

    generic = render_without_sending(:generic, context)
    assert_equal "Sent when the app needs to reach someone and no specific type fits.", generic.fetch(:trigger)
    assert_equal "Hi Ada, you have a new notification", generic.fetch(:title)
    assert_equal "Ada, there's something new for you.", generic.fetch(:body)
  end

  test "the French locale filter renders French title, body, and trigger" do
    comment = render_without_sending(:page_comment, context(locale: "fr"))

    assert_equal "Envoyée quand quelqu’un commente une page que vous pouvez voir.", comment.fetch(:trigger)
    assert_equal "Ada a commenté Getting Started", comment.fetch(:title)
    assert_equal "Ada a écrit : Can we add a screenshot here?", comment.fetch(:body)
    assert_equal "Par défaut : Dans l’app. Obligatoires : Aucun.", comment.fetch(:channels)
  end

  test "declared keys win over stored notifications of the same type" do
    RecordingStudioNotifications::Notification.create!(
      notification_type: "page_comment",
      title_key: "dummy.notifications.literal.title",
      body_key: "dummy.notifications.literal.body",
      params: { text: "Stored title", body: "Stored body" },
      recipient: @recipient
    )

    comment = render_without_sending(:page_comment, context)

    assert_equal "Ada commented on Getting Started", comment.fetch(:title)
    assert_equal "Ada wrote: Can we add a screenshot here?", comment.fetch(:body)
  end

  test "a stored notification does not change the catalog preview" do
    store_notification(text: "Newest title", body: "Newest body", created_at: 1.minute.ago)

    cells = render_without_sending(:catalog_fallback, context)

    assert_equal "Sample", cells.fetch(:title)
    assert_equal "Sample", cells.fetch(:body)
    assert_equal I18n.t("recording_studio.notifications.types.generic.trigger", locale: :en), cells.fetch(:trigger)
  end

  test "the locale filter picks the language and falls back to the default for blank or unknown values" do
    french = render_without_sending(:catalog_fallback, context(locale: "fr"))

    assert_equal I18n.t("recording_studio.notifications.types.generic.trigger", locale: :fr), french.fetch(:trigger)
    assert_equal "Sample", french.fetch(:title)
    assert_equal "Par défaut : Dans l’app. Obligatoires : Aucun.", french.fetch(:channels)
    assert_equal "Par défaut : Instantané. Permises : Instantané.", french.fetch(:cadence)

    [nil, "", "de"].each do |locale|
      rendered = render_without_sending(:catalog_fallback, context(locale: locale))
      assert_equal I18n.t("recording_studio.notifications.types.generic.trigger", locale: :en), rendered.fetch(:trigger)
    end
  end

  test "the shipped helper accepts every product type in English and French" do
    assert_notification_types_valid(types: PRODUCT_TYPES, locales: %i[en fr])
  end

  test "the locale filter defaults to the app's current default locale" do
    filter = Screen.filters.find { |candidate| candidate.key == :locale }

    assert_equal %w[en fr xx], filter.allowed_values
    assert_equal "en", filter.normalize({})
    assert_nil filter.normalize({ "locale" => "" })

    previous = I18n.default_locale
    I18n.default_locale = :fr
    assert_equal "fr", filter.normalize({})
  ensure
    I18n.default_locale = previous
  end

  test "every dummy type renders in the default locale without a fallback" do
    PRODUCT_TYPES.each do |key|
      cells = render_without_sending(key, context)
      type = RecordingStudioNotifications.notification_types.fetch(key)
      locale = I18n.default_locale

      assert_equal rendered_copy(type.title_key, type, locale), cells.fetch(:title), key
      assert_equal rendered_copy(type.body_key, type, locale), cells.fetch(:body), key
      refute_includes cells.fetch(:title), "%{", key.to_s
      refute_includes cells.fetch(:body), "%{", key.to_s
      refute_equal RecordingStudioNotifications::Translation.fallback_text, cells.fetch(:title)
      assert_equal "", cells.fetch(:translation), key
    end
  end

  test "a missing translation is marked for the selected locale" do
    missing = render_without_sending(:page_comment, context(locale: "xx"))
    french = render_without_sending(:page_comment, context(locale: "fr"))

    assert_equal "Missing translation", missing.fetch(:translation)
    assert_equal "", french.fetch(:translation)
  end

  test "channel and cadence columns list default, required, and allowed values" do
    cells = render_without_sending(:system_announcement, context)

    assert_equal "Default: None. Required: In app.", cells.fetch(:channels)
    assert_equal "Default: Instant. Allowed: Instant, Daily, Weekly.", cells.fetch(:cadence)
  end

  test "audience column labels user and admin types in the selected language" do
    comment = render_without_sending(:page_comment, context)
    announcement = render_without_sending(:system_announcement, context)
    french = render_without_sending(:system_announcement, context(locale: "fr"))

    assert_equal "User", comment.fetch(:audience)
    assert_equal "Admin", announcement.fetch(:audience)
    assert_equal "Admin", french.fetch(:audience)
    assert_includes Screen.table.columns.map(&:key), :audience
  end

  private

  def context(locale: nil)
    RecordingStudioAdmin::Context.new(filter_values: { locale: locale })
  end

  def render_without_sending(key, admin_context)
    cells = nil
    assert_no_difference -> { RecordingStudioNotifications::Delivery.count } do
      assert_no_difference -> { RecordingStudioNotifications::Notification.count } do
        row = Screen.rows.find { |candidate| candidate.type.key == key }
        cells = Screen.table.columns.to_h { |column| [column.key, column.cell(row, admin_context)] }
      end
    end
    cells
  end

  def rendered_copy(key, type, locale)
    I18n.t(key, **type.sample_params, locale: locale, fallback: false)
  end

  def store_notification(text:, body:, created_at:)
    RecordingStudioNotifications::Notification.create!(
      notification_type: "catalog_fallback",
      title_key: "dummy.notifications.literal.title",
      body_key: (body && "dummy.notifications.literal.body"),
      params: { text: text, body: body }.compact,
      recipient: @recipient,
      created_at: created_at
    )
  end
end
