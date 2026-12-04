# frozen_string_literal: true

require "test_helper"

class NotificationTypeRegistryTest < Minitest::Test
  def setup
    @registry = RecordingStudioNotifications::NotificationTypeRegistry.new
  end

  def test_omitted_channel_options_are_an_empty_frozen_hash
    registered = @registry.register(:plain, label_key: "recording_studio.notifications.types.generic.label")

    assert_equal({}, registered.channel_options)
    assert registered.channel_options.frozen?
    assert_equal :optional_root, registered.scope
    assert_equal :individual, registered.default_cadence
  end

  def test_channel_options_are_stored_with_symbol_keys_and_frozen
    source = {
      "email" => {
        "individual_mailer" => "PageCommentMailer",
        rollup_mailer: "PageCommentRollupMailer"
      }
    }

    registered = @registry.register(
      :page_comment,
      label_key: "recording_studio.notifications.types.generic.label",
      default_channels: [:in_app],
      available_channels: %i[in_app email],
      channel_options: source
    )

    assert_equal "PageCommentMailer", registered.channel_options.dig(:email, :individual_mailer)
    assert_equal "PageCommentRollupMailer", registered.channel_options.dig(:email, :rollup_mailer)
    assert registered.channel_options.frozen?
    assert registered.channel_options.fetch(:email).frozen?

    source["email"]["individual_mailer"] = "Changed"
    assert_equal "PageCommentMailer", registered.channel_options.dig(:email, :individual_mailer)
    assert_raises(FrozenError) { registered.channel_options[:email][:extra] = "nope" }
  end

  def test_unknown_top_level_register_options_still_raise
    error = assert_raises(ArgumentError) do
      @registry.register(:page_comment, label_key: "recording_studio.notifications.types.generic.label", individual_mailer: "PageCommentMailer")
    end

    assert_equal "unknown register option: individual_mailer", error.message
    refute @registry.registered?(:page_comment)
  end

  def test_channel_options_channel_must_be_available
    error = assert_raises(ArgumentError) do
      @registry.register(
        :page_comment,
        label_key: "recording_studio.notifications.types.generic.label",
        available_channels: [:in_app],
        channel_options: { emial: { individual_mailer: "PageCommentMailer" } }
      )
    end

    assert_equal "channel_options channel :emial must be available", error.message
    refute @registry.registered?(:page_comment)

    registered = @registry.register(
      :page_comment,
      label_key: "recording_studio.notifications.types.generic.label",
      available_channels: [:email],
      channel_options: { email: { individual_mailer: "PageCommentMailer" } }
    )
    assert_equal "PageCommentMailer", registered.channel_options.dig(:email, :individual_mailer)
  end

  def test_channel_options_must_be_hashes
    error = assert_raises(ArgumentError) do
      @registry.register(:page_comment, label_key: "recording_studio.notifications.types.generic.label", channel_options: "email")
    end
    assert_equal "channel_options must be a Hash", error.message

    nested = assert_raises(ArgumentError) do
      @registry.register(
        :page_comment,
        label_key: "recording_studio.notifications.types.generic.label",
        channel_options: { email: "PageCommentMailer" }
      )
    end
    assert_equal "channel_options for email must be a Hash", nested.message

    blank = assert_raises(ArgumentError) do
      @registry.register(:page_comment, label_key: "recording_studio.notifications.types.generic.label", channel_options: { "" => {} })
    end
    assert_equal "channel_options channel is required", blank.message
  end

  def test_existing_register_options_are_unchanged
    registered = @registry.register(
      :weekly_digest,
      label_key: "recording_studio.notifications.types.generic.label",
      description_key: "recording_studio.notifications.types.generic.description",
      icon: :bell,
      default_channels: [:email],
      required_channels: [],
      available_channels: %i[in_app email],
      scope: :root,
      category: :collaboration,
      creation_action: :create_digest,
      allowed_cadences: %i[individual weekly],
      default_cadence: :weekly,
      required_cadence: :weekly,
      visible_to: ->(recipient) { recipient },
      inbox: false
    )

    assert_equal :weekly_digest, registered.key
    assert_equal "recording_studio.notifications.types.generic.label", registered.label_key
    assert_equal "recording_studio.notifications.types.generic.description", registered.description_key
    refute_includes RecordingStudioNotifications::NotificationType.members, :label
    refute_includes RecordingStudioNotifications::NotificationType.members, :description
    assert_equal "Generic notification", registered.localized_label
    assert_equal "Default notification type for host applications.", registered.localized_description
    assert_equal :bell, registered.icon
    assert_equal [:email], registered.default_channels
    assert_equal [], registered.required_channels
    assert_equal %i[in_app email], registered.available_channels
    assert_equal :root, registered.scope
    assert_equal :collaboration, registered.category
    assert_equal :create_digest, registered.creation_action
    assert_equal %i[individual weekly], registered.allowed_cadences
    assert_equal :weekly, registered.default_cadence
    assert_equal :weekly, registered.required_cadence
    assert_equal false, registered.inbox
    assert_equal({}, registered.channel_options)
    assert registered.visible_to?(:person)
    assert_nil registered.title_key
    assert_nil registered.body_key
    assert_nil registered.trigger_key
    assert_equal({}, registered.sample_params)
  end

  def test_catalog_options_are_stored_and_sample_params_are_a_frozen_copy
    source = { "name" => "Ada", page: { "title" => "Roadmap" } }

    registered = @registry.register(
      :page_comment,
      label_key: "recording_studio.notifications.types.generic.label",
      title_key: " dummy.notifications.types.page_comment.title ",
      body_key: "dummy.notifications.types.page_comment.body",
      trigger_key: "dummy.notifications.types.page_comment.trigger",
      sample_params: source
    )

    assert_equal "dummy.notifications.types.page_comment.title", registered.title_key
    assert_equal "dummy.notifications.types.page_comment.body", registered.body_key
    assert_equal "dummy.notifications.types.page_comment.trigger", registered.trigger_key
    assert_equal({ name: "Ada", page: { title: "Roadmap" } }, registered.sample_params)
    assert registered.sample_params.frozen?
    assert registered.sample_params.fetch(:page).frozen?
    assert_raises(FrozenError) { registered.sample_params[:name] = "Grace" }

    source["name"] = "Grace"
    source[:page]["title"] = "Changed"
    source[:extra] = "nope"
    assert_equal({ name: "Ada", page: { title: "Roadmap" } }, registered.sample_params)
    assert_same registered, @registry.fetch(:page_comment)
  end

  def test_omitted_or_blank_catalog_options_are_nil_and_sample_params_empty
    omitted = @registry.register(:plain, label_key: "recording_studio.notifications.types.generic.label")
    blank = @registry.register(
      :blank,
      label_key: "recording_studio.notifications.types.generic.label",
      title_key: " ",
      body_key: "",
      trigger_key: nil,
      sample_params: nil
    )

    [omitted, blank].each do |registered|
      assert_nil registered.title_key
      assert_nil registered.body_key
      assert_nil registered.trigger_key
      assert_equal({}, registered.sample_params)
      assert registered.sample_params.frozen?
    end
  end

  def test_catalog_keys_must_be_full_i18n_keys
    %i[title_key body_key trigger_key].each do |option|
      error = assert_raises(ArgumentError) do
        @registry.register(:page_comment, label_key: "recording_studio.notifications.types.generic.label", option => "Someone commented")
      end

      assert_equal "#{option} must be a full I18n key", error.message
      refute @registry.registered?(:page_comment)
    end
  end

  def test_sample_params_must_be_a_hash
    error = assert_raises(ArgumentError) do
      @registry.register(:page_comment, label_key: "recording_studio.notifications.types.generic.label", sample_params: %w[name Ada])
    end

    assert_equal "sample_params must be a Hash", error.message
    refute @registry.registered?(:page_comment)
  end
end
