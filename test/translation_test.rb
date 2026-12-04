# frozen_string_literal: true

require "test_helper"
require "json"
require "recording_studio_notifications/services/inbox_grouping"

class TranslationTest < Minitest::Test
  Translation = RecordingStudioNotifications::Translation

  TranslatedNotice = Struct.new(:title_key, :body_key, :params, :recipient, :notification_type, :created_at, :unread, keyword_init: true) do
    def title
      Translation.display(title_key, params || {})
    end

    def body
      return if body_key.nil? || body_key.empty?

      Translation.display(body_key, params || {})
    end

    def unread?
      unread
    end
  end

  def setup
    @previous_locales = I18n.available_locales
    I18n.available_locales = %i[en fr]
    # rubocop:disable Style/FormatStringToken -- these strings are I18n interpolation templates
    I18n.backend.store_translations(:en, sample_copy("Hello %{name}", "English body", "Weekly digest", "A weekly summary"))
    I18n.backend.store_translations(:fr, sample_copy("Bonjour %{name}", "Corps français", "Résumé hebdomadaire", "Un résumé"))
    # rubocop:enable Style/FormatStringToken
  end

  def teardown
    I18n.available_locales = @previous_locales
    I18n.locale = :en
  end

  def test_locale_switching_changes_rendered_text
    params = { name: "Ada" }

    assert_equal "Hello Ada", I18n.with_locale(:en) { Translation.display("sample.notice.title", params) }
    assert_equal "Bonjour Ada", I18n.with_locale(:fr) { Translation.display("sample.notice.title", params) }
  end

  def test_missing_locale_falls_back_to_the_default_locale
    I18n.backend.store_translations(:fr, sample: { notice: { body: Translation::SENTINEL } })

    text = I18n.with_locale(:fr) { Translation.display("sample.notice.body") }

    assert_equal "English body", text
    refute_includes text.downcase, "translation missing"
  end

  def test_params_interpolate_as_plain_text
    raw = "<script>alert(1)</script>"
    text = Translation.display("sample.notice.title", { name: raw })

    assert_equal "Hello #{raw}", text
    assert_instance_of String, text
  end

  def test_unknown_key_raises_in_test_and_display_uses_the_generic_label
    error = assert_raises(RecordingStudioNotifications::UnknownTranslation) do
      Translation.translate("sample.notice.absent")
    end
    assert_includes error.message, "sample.notice.absent"

    assert_equal "Notification", Translation.display("sample.notice.absent")
  end

  def test_registry_stores_keys_and_resolves_them_later
    registry = RecordingStudioNotifications::NotificationTypeRegistry.new
    registered = registry.register(
      :weekly_digest,
      title_key: "dummy.notifications.literal.title",
      body_key: "dummy.notifications.literal.sentence",
      trigger_key: "recording_studio.notifications.types.generic.trigger",
      params: %i[text],
      sample_params: { text: "Sample" },

      label_key: "sample.type.label",
      description_key: "sample.type.description"
    )

    assert_equal "sample.type.label", registered.label_key
    assert_equal "sample.type.description", registered.description_key
    refute_includes registered.members, :label
    refute_includes registered.members, :description
    assert_equal "Weekly digest", registered.localized_label
    assert_equal "Résumé hebdomadaire", registered.localized_label(locale: :fr)
    assert_equal "Un résumé", registered.localized_description(locale: :fr)

    error = assert_raises(ArgumentError) do
      registry.register(:legacy, label_key: "sample.type.label", label: "Weekly digest", description: "A digest")
    end
    assert_includes error.message, "label"
    assert_includes error.message, "description"
  end

  def test_recipient_locale_drives_adapter_rendering
    recipient = Struct.new(:locale).new("fr")
    other = Struct.new(:locale).new("zz")
    notice = TranslatedNotice.new(
      title_key: "sample.notice.title",
      body_key: "sample.notice.body",
      params: { name: "Ada" },
      recipient: recipient,
      notification_type: :weekly_digest,
      created_at: Time.utc(2026, 7, 3),
      unread: true
    )
    adapter = RecordingStudioNotifications::Channels::InAppAdapter.new

    rendered = adapter.rendered_content(notice)

    assert_equal "Bonjour Ada", rendered[:title]
    assert_equal "Corps français", rendered[:body]
    assert_equal :en, Translation.recipient_locale(other)
    assert_equal :en, Translation.recipient_locale(nil)
  end

  def test_rollup_label_and_menu_json_use_the_same_resolver
    registry = RecordingStudioNotifications::NotificationTypeRegistry.new
    registry.register(
      :sample_digest,
      label_key: "sample.type.label",
      title_key: "recording_studio.notifications.types.generic.title",
      body_key: "recording_studio.notifications.types.generic.body",
      trigger_key: "recording_studio.notifications.types.generic.trigger",
      params: %i[name],
      sample_params: { name: "Ada" },
      scope: :global
    )
    group = RecordingStudioNotifications::Services::InboxGrouping::Group.new(
      notification_type: :sample_digest,
      cadence: :daily,
      period_starts_at: Time.utc(2026, 7, 3),
      period_ends_at: Time.utc(2026, 7, 4),
      time_zone: ActiveSupport::TimeZone["UTC"],
      notifications: [],
      id: "sample-digest"
    )

    RecordingStudioNotifications.stub(:notification_types, registry) do
      assert_equal "Weekly digest", group.notification_type_label
      assert_equal "Résumé hebdomadaire", I18n.with_locale(:fr) { group.notification_type_label }
    end

    notice = TranslatedNotice.new(
      title_key: "sample.notice.title",
      body_key: "sample.notice.body",
      params: { name: "<Ada>" },
      notification_type: :sample_digest,
      created_at: Time.utc(2026, 7, 3),
      unread: true
    )
    payload = RecordingStudioNotifications::MenuPayload.serialize(notification: notice, href: "/notifications/1")
    json = JSON.generate(payload)

    assert_equal "Hello <Ada>", payload[:title]
    assert_includes json, "Hello <Ada>"
    assert_instance_of String, payload[:title]
  end

  def test_migration_drops_saved_text_before_adding_keys
    source = File.read(File.expand_path("../db/migrate/20261203010000_replace_notification_text_with_translation_keys.rb", __dir__))

    assert_includes source, "DELETE FROM recording_studio_notifications_replies"
    assert_includes source, "DELETE FROM recording_studio_notifications_deliveries"
    assert_includes source, "DELETE FROM recording_studio_notifications_notifications"
    assert_includes source, "remove_column :recording_studio_notifications_notifications, :title"
    assert_includes source, "remove_column :recording_studio_notifications_notifications, :body"
    assert_includes source, ":title_key"
    assert_includes source, ":body_key"
    assert_includes source, ":params"
    assert_includes source, "IrreversibleMigration"
  end

  private

  def sample_copy(title, body, label, description)
    {
      sample: {
        notice: { title: title, body: body },
        type: { label: label, description: description }
      }
    }
  end
end
