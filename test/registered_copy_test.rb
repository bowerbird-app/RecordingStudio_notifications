# frozen_string_literal: true

require "test_helper"
require "recording_studio_notifications/test_helpers"

class RegisteredCopyTest < Minitest::Test
  include RecordingStudioNotifications::TestHelpers

  Copy = RecordingStudioNotifications::RegisteredCopy

  def setup
    @registry = RecordingStudioNotifications.notification_types
    register_copy
  end

  def test_shipped_generic_type_is_valid_in_english
    assert_notification_types_valid(types: [:generic], locales: [:en])
  end

  def test_resolve_uses_the_registered_keys_and_stores_string_params
    resolved = Copy.resolve!(notification_type: :page_comment, params: { name: "Ada", page: "Notes" })

    assert_equal "app.notifications.page_comment.title", resolved.fetch(:title_key)
    assert_equal "app.notifications.page_comment.body", resolved.fetch(:body_key)
    assert_equal({ "name" => "Ada", "page" => "Notes" }, resolved.fetch(:params))
  end

  def test_a_missing_declared_param_raises
    error = assert_raises(ArgumentError) { Copy.resolve!(notification_type: :page_comment, params: { name: "Ada" }) }

    assert_equal "params is missing page", error.message
  end

  def test_an_unknown_param_raises
    error = assert_raises(ArgumentError) do
      Copy.resolve!(notification_type: :page_comment, params: { name: "Ada", page: "Notes", extra: "nope" })
    end

    assert_equal "unknown param extra", error.message
  end

  def test_an_empty_param_list_rejects_any_key
    register_copy(params: [], sample_params: {})

    resolved = Copy.resolve!(notification_type: :page_comment, params: {})
    assert_equal({}, resolved.fetch(:params))

    error = assert_raises(ArgumentError) { Copy.resolve!(notification_type: :page_comment, params: { text: "Hello" }) }
    assert_equal "unknown param text", error.message
  end

  def test_an_unregistered_type_raises
    error = assert_raises(ArgumentError) { Copy.resolve!(notification_type: :missing, params: {}) }

    assert_equal "notification_type is not registered", error.message
  end

  def test_notify_rejects_title_and_body_keys
    recipient = Object.new

    error = assert_raises(ArgumentError) do
      RecordingStudioNotifications::Services::Notify.new(
        notification_type: :page_comment,
        recipient: recipient,
        title_key: "app.notifications.other.title"
      )
    end
    assert_includes error.message, "title_key: is registered on the notification type"
    assert_includes error.message, "v0.25"

    error = assert_raises(ArgumentError) do
      RecordingStudioNotifications::Services::Notify.new(
        notification_type: :page_comment,
        recipient: recipient,
        body_key: nil
      )
    end
    assert_includes error.message, "body_key: is registered on the notification type"
  end

  def test_helper_warns_when_a_type_has_no_trigger_and_fails_on_a_missing_key
    type = Struct.new(:key, :title_key, :body_key, :trigger_key, :params, :sample_params).new(
      :generic,
      "recording_studio.notifications.types.generic.title",
      "recording_studio.notifications.types.generic.body",
      nil,
      [:name],
      { name: "Ada" }
    )
    _out, err = capture_io { assert_notification_types_valid(types: [type], locales: [:en]) }
    assert_includes err, "generic has no trigger_key"

    type.trigger_key = "recording_studio.notifications.types.generic.trigger"
    type.title_key = "app.notifications.missing.title"
    error = assert_raises(Minitest::Assertion) { assert_notification_types_valid(types: [type], locales: [:en]) }
    assert_includes error.message, "missing in en"
  end

  private

  def register_copy(params: %i[name page], sample_params: { name: "Ada", page: "Notes" })
    store_copy
    @registry.register(
      :page_comment,
      label_key: "recording_studio.notifications.types.generic.label",
      title_key: "app.notifications.page_comment.title",
      body_key: "app.notifications.page_comment.body",
      trigger_key: "app.notifications.page_comment.trigger",
      params: params,
      sample_params: sample_params
    )
  end

  def store_copy
    I18n.backend.store_translations(
      :en,
      app: {
        notifications: {
          page_comment: {
            title: "Hello %{name}", # rubocop:disable Style/FormatStringToken
            body: "%{name} on %{page}", # rubocop:disable Style/FormatStringToken
            trigger: "Sent when someone comments."
          }
        }
      }
    )
  end
end
