# frozen_string_literal: true

require "test_helper"

class NotificationsApiOptionalChannelsTest < ActionDispatch::IntegrationTest
  API_ROOT = "/recording_studio_api/api/v1"

  setup do
    @owner = User.create!(
      email: "notifications-api-optional-#{SecureRandom.uuid}@example.test",
      password: "Password123!",
      password_confirmation: "Password123!"
    )
    Current.actor = @owner
    @workspace = Workspace.create!(name: "Notifications API optional #{SecureRandom.hex(4)}")
    @root = RecordingStudio.create_root_recording!(@workspace, actor: @owner)
    bootstrap_owner!(@root, @owner)
    @issued = issue_token_for(@owner, @root)
    @actor = @issued.fetch(:api_client)
    @original_auto = RecordingStudioNotifications.configuration.auto_default_channels
    RecordingStudioNotifications.notification_types.register(
      :api_optional_push,
      label_key: "dummy.notifications.types.page_comment.label",
      title_key: "dummy.notifications.literal.title",
      body_key: "dummy.notifications.literal.sentence",
      trigger_key: "recording_studio.notifications.types.generic.trigger",
      params: %i[text],
      sample_params: { text: "Sample" },
      scope: :optional_root,
      default_channels: %i[in_app ghost_push],
      available_channels: %i[in_app ghost_push]
    )
  end

  teardown do
    RecordingStudioNotifications.configuration.auto_default_channels = @original_auto
    Current.actor = nil
  end

  test "preferences hide and reject an unregistered optional channel" do
    get "#{API_ROOT}/notifications/preferences",
        headers: bearer_headers(@issued.fetch(:token)),
        as: :json
    assert_response :success

    type = response.parsed_body.fetch("notification_types").find do |row|
      row.fetch("notification_type") == "api_optional_push"
    end
    assert type
    channels = type.fetch("channels").map { |row| row.fetch("channel") }
    assert_equal [ "in_app" ], channels

    patch "#{API_ROOT}/notifications/preferences",
          headers: bearer_headers(@issued.fetch(:token)),
          params: { notification_type: "api_optional_push", channel: "ghost_push", enabled: false },
          as: :json
    assert_response :unprocessable_entity
    error = response.parsed_body.fetch("error")
    assert_equal "invalid_channel", error.fetch("details").first.fetch("code")
    refute RecordingStudioNotifications::Preference.exists?(
      recipient: @actor,
      notification_type: "api_optional_push",
      channel: "ghost_push"
    )
  end

  test "preferences serialize auto default channels until a preference is saved" do
    register_push_adapter
    RecordingStudioNotifications.notification_types.register(
      :api_auto_push,
      label_key: "dummy.notifications.types.page_comment.label",
      title_key: "dummy.notifications.literal.title",
      body_key: "dummy.notifications.literal.sentence",
      trigger_key: "recording_studio.notifications.types.generic.trigger",
      params: %i[text],
      sample_params: { text: "Sample" },
      scope: :optional_root,
      default_channels: [ :in_app ],
      available_channels: %i[in_app push]
    )
    RecordingStudioNotifications.configuration.auto_default_channels = [ :push ]

    get "#{API_ROOT}/notifications/preferences",
        headers: bearer_headers(@issued.fetch(:token)),
        as: :json
    assert_response :success

    type = response.parsed_body.fetch("notification_types").find do |row|
      row.fetch("notification_type") == "api_auto_push"
    end
    push = type.fetch("channels").find { |row| row.fetch("channel") == "push" }
    assert_equal true, push.fetch("enabled")
    assert_equal false, push.fetch("saved")

    RecordingStudioNotifications::Preference.set!(
      recipient: @actor,
      notification_type: :api_auto_push,
      channel: :push,
      enabled: false
    )

    get "#{API_ROOT}/notifications/preferences",
        headers: bearer_headers(@issued.fetch(:token)),
        as: :json
    type = response.parsed_body.fetch("notification_types").find do |row|
      row.fetch("notification_type") == "api_auto_push"
    end
    push = type.fetch("channels").find { |row| row.fetch("channel") == "push" }
    assert_equal false, push.fetch("enabled")
    assert_equal true, push.fetch("saved")
  end

  private

  def register_push_adapter
    return if RecordingStudioNotifications.channels.registered?(:push)

    adapter = Object.new
    adapter.define_singleton_method(:deliver) { |notification:, delivery:| delivery.mark_delivered! }
    RecordingStudioNotifications.channels.register(:push, adapter)
  end

  def bearer_headers(token)
    { "Authorization" => "Bearer #{token}", "Accept" => "application/json" }
  end

  def bootstrap_owner!(recording, actor)
    result = RecordingStudioAccessible.bootstrap_owner_access!(recording: recording, actor: actor)
    raise result.error if result.failure?
  end

  def issue_token_for(actor, root)
    original = RecordingStudioAccessible.configuration.access_management_authorizer
    RecordingStudioAccessible.configuration.access_management_authorizer = ->(**) { true }
    provision = RecordingStudioApi::Services::ProvisionApiClient.call(
      access_point_recording: root,
      manager_actor: actor,
      role: :view,
      name: "Notifications API optional #{SecureRandom.hex(4)}"
    )
    raise provision.error unless provision.success?

    token_result = RecordingStudioApi::Services::IssueOauthAccessToken.call(
      grant_type: "client_credentials",
      client_id: provision.value.fetch(:credential).oauth_client_id,
      client_secret: provision.value.fetch(:token)
    )
    raise token_result.error unless token_result.success?

    {
      token: token_result.value.fetch(:access_token),
      access_recording: provision.value.fetch(:access_recording),
      api_client: provision.value.fetch(:api_client)
    }
  ensure
    RecordingStudioAccessible.configuration.access_management_authorizer = original
  end
end
