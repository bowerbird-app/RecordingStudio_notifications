# frozen_string_literal: true

require "test_helper"

class NotificationsApiTest < ActionDispatch::IntegrationTest
  API_ROOT = "/recording_studio_api/api/v1"

  setup do
    @owner = User.create!(
      email: "notifications-api-#{SecureRandom.uuid}@example.test",
      password: "Password123!",
      password_confirmation: "Password123!"
    )
    Current.actor = @owner
    @workspace = Workspace.create!(name: "Notifications API #{SecureRandom.hex(4)}")
    @root = RecordingStudio.create_root_recording!(@workspace, actor: @owner)
    bootstrap_owner!(@root, @owner)
    grant_admin_root_view!(@owner)
    @issued = issue_token_for(@owner, @root)
    @actor = @issued.fetch(:api_client)
    grant_admin_root_view!(@actor)
    @other = User.create!(
      email: "notifications-api-other-#{SecureRandom.uuid}@example.test",
      password: "Password123!",
      password_confirmation: "Password123!"
    )
    RecordingStudioNotifications.notification_types.register(
      :api_notice,
      label_key: "dummy.notifications.types.page_comment.label",
      title_key: "dummy.notifications.literal.title",
      body_key: "dummy.notifications.literal.sentence",
      trigger_key: "recording_studio.notifications.types.generic.trigger",
      params: %i[text],
      sample_params: { text: "Sample" },
      scope: :optional_root,
      default_channels: [:in_app],
      available_channels: %i[in_app email]
    )
    RecordingStudioNotifications::Preference.set_cadence!(
      recipient: @actor,
      notification_type: :page_comment,
      cadence: :individual
    )
    @notification = notify!(recipient: @actor, title: "API inbox #{SecureRandom.hex(4)}")
    @foreign = notify!(recipient: @other, title: "Someone else #{SecureRandom.hex(4)}")
  end

  teardown do
    Current.actor = nil
  end

  test "public API registers Notification without generic notification CRUD" do
    registration = RecordingStudioApi.recordable_registration_for("Notification", api: :public)
    assert registration
    assert_equal %i[index show].sort, registration.operations.sort
    assert_nil RecordingStudioApi.recordable_type_for_resource("notifications", api: :public)
    if RecordingStudioApi.configuration.api_names.include?("operations")
      assert_nil RecordingStudioApi.recordable_registration_for("Notification", api: :operations)
    end

    get_collection = recognize_api("/api/v1/notifications", :get)
    get_member = recognize_api("/api/v1/notifications/#{@notification.id}", :get)
    post_collection = recognize_api("/api/v1/notifications", :post)
    patch_member = recognize_api("/api/v1/notifications/#{@notification.id}", :patch)
    delete_member = recognize_api("/api/v1/notifications/#{@notification.id}", :delete)

    assert_equal "recording_studio_api/api/v1/registered_endpoints", get_collection[:controller]
    assert_equal "invoke", get_collection[:action]
    assert_equal "recording_studio_api/api/v1/registered_endpoints", get_member[:controller]
    assert_equal "invoke", get_member[:action]
    assert_equal "recording_studio_api/api/v1/registered_endpoints", post_collection[:controller]
    assert_equal "recording_studio_api/api/v1/registered_endpoints", patch_member[:controller]
    assert_equal "recording_studio_api/api/v1/registered_endpoints", delete_member[:controller]

    token = bearer_headers(@issued.fetch(:token))
    post "#{API_ROOT}/notifications", headers: token, as: :json
    assert_response :method_not_allowed
    patch "#{API_ROOT}/notifications/#{@notification.id}", headers: token, as: :json
    assert_response :method_not_allowed
    delete "#{API_ROOT}/notifications/#{@notification.id}", headers: token, as: :json
    assert_response :method_not_allowed
    assert RecordingStudioNotifications::Notification.exists?(@notification.id)
  end

  test "catalog lists every notifications endpoint" do
    RecordingStudioNotifications::Api::ENDPOINTS.each do |endpoint|
      registered = RecordingStudioApi.registered_endpoint(endpoint.fetch(:name))
      assert registered, "missing #{endpoint.fetch(:name)}"
      assert_equal endpoint.fetch(:http_verb), registered.http_verb
      assert_equal endpoint.fetch(:path), registered.path
      assert registered.openapi[:title]
      assert registered.openapi[:summary]
      assert registered.openapi[:description]
      refute registered.scopes_recording? if endpoint.fetch(:path).include?(":id")
    end
  end

  test "inbox index show and member actions work for the current actor" do
    get "#{API_ROOT}/notifications",
        params: { page: 1, per_page: 20 },
        headers: bearer_headers(@issued.fetch(:token)),
        as: :json

    assert_response :success
    payload = response.parsed_body
    ids = payload.fetch("records").map { |row| row.fetch("id") }
    assert_includes ids, @notification.id
    refute_includes ids, @foreign.id
    assert_equal 1, payload.fetch("meta").fetch("page")
    assert_equal 20, payload.fetch("meta").fetch("per_page")

    get "#{API_ROOT}/notifications/#{@notification.id}",
        headers: bearer_headers(@issued.fetch(:token)),
        as: :json
    assert_response :success
    assert_equal @notification.title, response.parsed_body.fetch("title")

    post "#{API_ROOT}/notifications/#{@notification.id}/mark_read",
         headers: bearer_headers(@issued.fetch(:token)),
         as: :json
    assert_response :success
    assert @notification.reload.read?

    post "#{API_ROOT}/notifications/#{@notification.id}/mark_unread",
         headers: bearer_headers(@issued.fetch(:token)),
         as: :json
    assert_response :success
    assert @notification.reload.unread?

    post "#{API_ROOT}/notifications/#{@notification.id}/archive",
         headers: bearer_headers(@issued.fetch(:token)),
         as: :json
    assert_response :success
    assert @notification.reload.archived?

    post "#{API_ROOT}/notifications/#{@notification.id}/unarchive",
         headers: bearer_headers(@issued.fetch(:token)),
         as: :json
    assert_response :success
    refute @notification.reload.archived?
  end

  test "unarchive restores an archived inbox notification" do
    post "#{API_ROOT}/notifications/#{@notification.id}/archive",
         headers: bearer_headers(@issued.fetch(:token)),
         as: :json
    assert_response :success
    assert @notification.reload.archived?

    get "#{API_ROOT}/notifications/#{@notification.id}",
        headers: bearer_headers(@issued.fetch(:token)),
        as: :json
    assert_response :not_found

    %i[mark_read mark_unread archive].each do |action|
      post "#{API_ROOT}/notifications/#{@notification.id}/#{action}",
           headers: bearer_headers(@issued.fetch(:token)),
           as: :json
      assert_response :not_found, "#{action} should 404 while archived"
    end

    post "#{API_ROOT}/notifications/#{@notification.id}/unarchive",
         headers: bearer_headers(@issued.fetch(:token)),
         as: :json
    assert_response :success
    refute @notification.reload.archived?

    get "#{API_ROOT}/notifications/#{@notification.id}",
        headers: bearer_headers(@issued.fetch(:token)),
        as: :json
    assert_response :success
  end

  test "archived rows stay out of the inbox until unarchive and delivery-only rows stay unreachable" do
    archived = notify!(recipient: @actor, title: "Archived #{SecureRandom.hex(4)}")
    archived.archive!
    delivery_only = notify!(
      recipient: @actor,
      title: "Email only #{SecureRandom.hex(4)}",
      inbox: false,
      channels: [ :email ]
    )

    get "#{API_ROOT}/notifications",
        headers: bearer_headers(@issued.fetch(:token)),
        as: :json
    assert_response :success
    ids = response.parsed_body.fetch("records").map { |row| row.fetch("id") }
    refute_includes ids, archived.id
    refute_includes ids, delivery_only.id
    assert_includes ids, @notification.id

    [
      archived,
      delivery_only
    ].each do |hidden|
      get "#{API_ROOT}/notifications/#{hidden.id}",
          headers: bearer_headers(@issued.fetch(:token)),
          as: :json
      assert_response :not_found, "show should 404 for #{hidden.title}"

      actions = %i[mark_read mark_unread archive]
      actions << :unarchive unless hidden.archived?
      actions.each do |action|
        post "#{API_ROOT}/notifications/#{hidden.id}/#{action}",
             headers: bearer_headers(@issued.fetch(:token)),
             as: :json
        assert_response :not_found, "#{action} should 404 for #{hidden.title}"
      end
    end
  end

  test "inbox pages default, clamp, and the next page is disjoint" do
    cap = RecordingStudioNotifications::NotificationsController::PER_PAGE
    extras = cap.times.map do |index|
      notify!(recipient: @actor, title: "Page row #{index} #{SecureRandom.hex(4)}")
    end
    inbox_ids = ([@notification] + extras).map(&:id)

    get "#{API_ROOT}/notifications",
        headers: bearer_headers(@issued.fetch(:token)),
        as: :json
    assert_response :success
    default_page = response.parsed_body
    default_ids = default_page.fetch("records").map { |row| row.fetch("id") }
    assert_equal cap, default_page.fetch("meta").fetch("per_page")
    assert_equal cap, default_ids.size
    assert_equal inbox_ids.size, default_page.fetch("meta").fetch("total_count")

    get "#{API_ROOT}/notifications",
        params: { per_page: cap + 50 },
        headers: bearer_headers(@issued.fetch(:token)),
        as: :json
    assert_response :success
    clamped = response.parsed_body
    assert_equal cap, clamped.fetch("meta").fetch("per_page")
    assert_equal cap, clamped.fetch("records").size

    get "#{API_ROOT}/notifications",
        params: { page: 2 },
        headers: bearer_headers(@issued.fetch(:token)),
        as: :json
    assert_response :success
    next_page = response.parsed_body
    next_ids = next_page.fetch("records").map { |row| row.fetch("id") }
    assert_equal cap, next_page.fetch("meta").fetch("per_page")
    assert_equal inbox_ids.size - cap, next_ids.size
    assert_empty default_ids & next_ids
    assert_equal inbox_ids.sort, (default_ids + next_ids).sort
  end

  test "a view role key can mark, archive, and update preferences" do
    actor = @issued.fetch(:access_recording).recordable.actor
    assert RecordingStudioAccessible.authorized?(actor: actor, recording: @root, role: :view)
    refute RecordingStudioAccessible.authorized?(actor: actor, recording: @root, role: :edit)

    %w[
      notifications_mark_read
      notifications.mark_unread
      notifications.archive
      notifications.unarchive
      notifications.update_preferences
    ].each do |name|
      assert_equal :view, RecordingStudioApi.registered_endpoint(name).required_role, name
    end

    %w[notifications_inbox notifications_show notifications.preferences].each do |name|
      assert_nil RecordingStudioApi.registered_endpoint(name).required_role, name
    end

    token = @issued.fetch(:token)
    post "#{API_ROOT}/notifications/#{@notification.id}/mark_read",
         headers: bearer_headers(token),
         as: :json
    assert_response :success
    assert @notification.reload.read?

    post "#{API_ROOT}/notifications/#{@notification.id}/mark_unread",
         headers: bearer_headers(token),
         as: :json
    assert_response :success
    assert @notification.reload.unread?

    post "#{API_ROOT}/notifications/#{@notification.id}/archive",
         headers: bearer_headers(token),
         as: :json
    assert_response :success
    assert @notification.reload.archived?

    post "#{API_ROOT}/notifications/#{@notification.id}/unarchive",
         headers: bearer_headers(token),
         as: :json
    assert_response :success
    refute @notification.reload.archived?

    patch "#{API_ROOT}/notifications/preferences",
          headers: bearer_headers(token),
          params: { notification_type: "page_comment", channel: "email", enabled: false },
          as: :json
    assert_response :success
    refute RecordingStudioNotifications::Preference.enabled_for?(
      recipient: @actor,
      notification_type: :page_comment,
      channel: :email,
      default: true
    )
  end

  test "preferences list includes registered types with defaults and saved settings" do
    RecordingStudioNotifications.notification_types.register(
      :hidden_from_api_actor,
      label_key: "dummy.notifications.types.page_comment.label",
      title_key: "dummy.notifications.literal.title",
      body_key: "dummy.notifications.literal.sentence",
      trigger_key: "recording_studio.notifications.types.generic.trigger",
      params: %i[text],
      sample_params: { text: "Sample" },
      scope: :optional_root,
      default_channels: [:in_app],
      available_channels: %i[in_app email],
      visible_to: ->(_recipient) { false }
    )
    RecordingStudioNotifications::Preference.set!(
      recipient: @other,
      notification_type: :page_comment,
      channel: :email,
      enabled: false
    )

    get "#{API_ROOT}/notifications/preferences",
        headers: bearer_headers(@issued.fetch(:token)),
        as: :json
    assert_response :success
    body = response.parsed_body
    assert body.key?("records")
    assert body.key?("notification_types")

    types = body.fetch("notification_types")
    keys = types.map { |row| row.fetch("notification_type") }
    assert_includes keys, "page_comment"
    assert_includes keys, "system_announcement"
    refute_includes keys, "hidden_from_api_actor"

    comment = types.find { |row| row.fetch("notification_type") == "page_comment" }
    email = comment.fetch("channels").find { |row| row.fetch("channel") == "email" }
    assert_equal false, email.fetch("required")
    assert_equal false, email.fetch("enabled")
    assert_equal false, email.fetch("saved")
    assert_includes comment.fetch("allowed_cadences"), "weekly"
    assert_equal "individual", comment.fetch("cadence")
    assert_equal true, comment.fetch("cadence_saved")

    announcement = types.find { |row| row.fetch("notification_type") == "system_announcement" }
    in_app = announcement.fetch("channels").find { |row| row.fetch("channel") == "in_app" }
    assert_equal true, in_app.fetch("required")
    assert_equal true, in_app.fetch("enabled")
    assert_equal false, in_app.fetch("saved")

    other_email = body.fetch("records").find do |row|
      row["channel"] == "email" && row["notification_type"] == "page_comment" && row["enabled"] == false
    end
    refute other_email
  end

  test "a user without manage_preferences cannot read or write preferences" do
    with_preferences_denied do
      get "#{API_ROOT}/notifications/preferences",
          headers: bearer_headers(@issued.fetch(:token)),
          as: :json
      assert_response :forbidden

      patch "#{API_ROOT}/notifications/preferences",
            headers: bearer_headers(@issued.fetch(:token)),
            params: { notification_type: "page_comment", channel: "email", enabled: false },
            as: :json
      assert_response :forbidden
    end

    assert RecordingStudioNotifications::Preference.enabled_for?(
      recipient: @actor,
      notification_type: :page_comment,
      channel: :email,
      default: true
    )
  end

  test "unknown notification_type with a channel is rejected and writes nothing" do
    assert_preference_rejected(
      { notification_type: "not_a_type", channel: "email", enabled: false },
      code: "invalid_notification_type"
    )
  end

  test "unknown channel is rejected and writes nothing" do
    assert_preference_rejected(
      { notification_type: "page_comment", channel: "carrier_pigeon", enabled: false },
      code: "invalid_channel"
    )
  end

  test "unknown notification_type with a cadence is rejected and writes nothing" do
    assert_preference_rejected(
      { notification_type: "not_a_type", cadence: "weekly" },
      code: "invalid_notification_type"
    )
  end

  test "unknown notification_type with no channel or cadence is rejected and writes nothing" do
    assert_preference_rejected(
      { notification_type: "not_a_type" },
      code: "invalid_notification_type"
    )
  end

  test "preferences get and update work for the current actor" do
    get "#{API_ROOT}/notifications/preferences",
        headers: bearer_headers(@issued.fetch(:token)),
        as: :json
    assert_response :success
    assert response.parsed_body.key?("records")

    patch "#{API_ROOT}/notifications/preferences",
          headers: bearer_headers(@issued.fetch(:token)),
          params: { notification_type: "page_comment", channel: "email", enabled: false },
          as: :json
    assert_response :success
    refute RecordingStudioNotifications::Preference.enabled_for?(
      recipient: @actor,
      notification_type: :page_comment,
      channel: :email,
      default: true
    )

    patch "#{API_ROOT}/notifications/preferences",
          headers: bearer_headers(@issued.fetch(:token)),
          params: { notification_type: "page_comment", cadence: "weekly" },
          as: :json
    assert_response :success
    assert_equal :weekly, RecordingStudioNotifications::Preference.cadence_for(
      recipient: @actor,
      notification_type: :page_comment,
      default: :daily
    )
  end

  test "preferences update without enabled leaves the channel row unchanged" do
    preference = RecordingStudioNotifications::Preference.set!(
      recipient: @actor,
      notification_type: :page_comment,
      channel: :email,
      enabled: true
    )

    patch "#{API_ROOT}/notifications/preferences",
          headers: bearer_headers(@issued.fetch(:token)),
          params: { notification_type: "page_comment", channel: "email" },
          as: :json

    assert_response :success
    assert preference.reload.enabled?
    email_row = response.parsed_body.fetch("records").find do |row|
      row["channel"] == "email" && row["notification_type"] == "page_comment"
    end
    assert email_row
    assert_equal true, email_row.fetch("enabled")
  end

  test "denied actor cannot read or change notifications" do
    RecordingStudio::Access.where(id: @issued.fetch(:access_recording).recordable_id).update_all(role: "")
    refute RecordingStudioAccessible.authorized?(
      actor: @issued.fetch(:access_recording).recordable.reload.actor,
      recording: @root,
      role: :view
    )

    [
      [:get, "#{API_ROOT}/notifications", {}],
      [:get, "#{API_ROOT}/notifications/#{@notification.id}", {}],
      [:post, "#{API_ROOT}/notifications/#{@notification.id}/mark_read", {}],
      [:post, "#{API_ROOT}/notifications/#{@notification.id}/mark_unread", {}],
      [:post, "#{API_ROOT}/notifications/#{@notification.id}/archive", {}],
      [:post, "#{API_ROOT}/notifications/#{@notification.id}/unarchive", {}],
      [:get, "#{API_ROOT}/notifications/preferences", {}],
      [:patch, "#{API_ROOT}/notifications/preferences", { notification_type: "page_comment", channel: "email", enabled: false }]
    ].each do |verb, path, params|
      send(verb, path, params: params, headers: bearer_headers(@issued.fetch(:token)), as: :json)
      assert_response :forbidden, "#{verb.upcase} #{path} should be forbidden"
    end
  end

  test "another recipient's notification is not visible" do
    get "#{API_ROOT}/notifications/#{@foreign.id}",
        headers: bearer_headers(@issued.fetch(:token)),
        as: :json
    assert_response :not_found

    [
      :mark_read,
      :mark_unread,
      :archive,
      :unarchive
    ].each do |action|
      post "#{API_ROOT}/notifications/#{@foreign.id}/#{action}",
           headers: bearer_headers(@issued.fetch(:token)),
           as: :json
      assert_response :not_found, "#{action} should 404 for another recipient"
    end
  end

  test "token sees its root and rootless notifications only" do
    other_workspace = Workspace.create!(name: "Other root #{SecureRandom.hex(4)}")
    other_root = RecordingStudio.create_root_recording!(other_workspace, actor: @owner)
    bootstrap_owner!(other_root, @owner)
    grant_view!(other_root, @actor)
    elsewhere = notify!(
      recipient: @actor,
      title: "Other root #{SecureRandom.hex(4)}",
      root_recording: other_root
    )
    global = RecordingStudioNotifications.notify(
      params: { name: "Ada", time: "22:00" },
      notification_type: :system_announcement,
      recipient: @actor,
      actor: @owner,
      deliver_later: false,
      idempotency_key: "notifications-api-global-#{SecureRandom.uuid}"
    )

    get "#{API_ROOT}/notifications",
        headers: bearer_headers(@issued.fetch(:token)),
        as: :json
    assert_response :success
    ids = response.parsed_body.fetch("records").map { |row| row.fetch("id") }
    assert_includes ids, @notification.id
    assert_includes ids, global.id
    refute_includes ids, elsewhere.id

    get "#{API_ROOT}/notifications/#{elsewhere.id}",
        headers: bearer_headers(@issued.fetch(:token)),
        as: :json
    assert_response :not_found

    %i[mark_read mark_unread archive unarchive].each do |action|
      post "#{API_ROOT}/notifications/#{elsewhere.id}/#{action}",
           headers: bearer_headers(@issued.fetch(:token)),
           as: :json
      assert_response :not_found, "#{action} should 404 outside the token root"
    end

    get "#{API_ROOT}/notifications/#{global.id}",
        headers: bearer_headers(@issued.fetch(:token)),
        as: :json
    assert_response :success
    assert_nil global.root_recording_id
  end

  private

  def with_preferences_denied
    klass = RecordingStudioNotifications::Services::NotificationAuthorization
    original = klass.method(:preferences_allowed?)
    klass.define_singleton_method(:preferences_allowed?) { |**| false }
    yield
  ensure
    klass.define_singleton_method(:preferences_allowed?) do |**kwargs|
      original.call(**kwargs)
    end
  end

  def assert_preference_rejected(params, code:)
    before = RecordingStudioNotifications::Preference.where(recipient: @actor).count

    patch "#{API_ROOT}/notifications/preferences",
          headers: bearer_headers(@issued.fetch(:token)),
          params: params,
          as: :json

    assert_response :unprocessable_entity
    error = response.parsed_body.fetch("error")
    details = error.fetch("details").first
    assert_equal code, details.fetch("code")
    assert_includes error.fetch("message"), "Allowed values:"
    Array(details["allowed"]).each do |value|
      assert_includes error.fetch("message"), value.to_s
    end
    assert_equal before, RecordingStudioNotifications::Preference.where(recipient: @actor).count
  end

  def recognize_api(path, method)
    RecordingStudioApi::Engine.routes.recognize_path(path, method: method)
  end

  def notify!(recipient:, title:, inbox: true, channels: nil, root_recording: @root)
    RecordingStudioNotifications.notify(
      params: { text: title },
      notification_type: :api_notice,
      recipient: recipient,
      actor: @owner,
      root_recording: root_recording,
      inbox: inbox,
      channels: channels,
      deliver_later: false,
      idempotency_key: "notifications-api-#{SecureRandom.uuid}"
    )
  end

  def bearer_headers(token)
    { "Authorization" => "Bearer #{token}", "Accept" => "application/json" }
  end

  def grant_view!(recording, actor)
    original = RecordingStudioAccessible.configuration.access_management_authorizer
    RecordingStudioAccessible.configuration.access_management_authorizer = ->(**) { true }
    result = RecordingStudioAccessible.grant_access(
      recording: recording,
      actor: actor,
      role: :view,
      manager_actor: @owner
    )
    raise result.error if result.failure?
  ensure
    RecordingStudioAccessible.configuration.access_management_authorizer = original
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
      name: "Notifications API #{SecureRandom.hex(4)}"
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
