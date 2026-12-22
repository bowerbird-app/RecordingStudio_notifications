# frozen_string_literal: true

module AdminRootAccessHelper
  def ensure_admin_root_recording!(actor)
    admin_root = AdminRoot.first_or_create!
    recording = RecordingStudio.root_recording_for(admin_root)
    return recording if recording

    previous_actor = Current.actor
    Current.actor = actor
    created = RecordingStudio.create_root_recording!(admin_root, actor: actor)
    Current.actor = previous_actor
    created
  end

  def grant_admin_root_view!(actor, role: :view)
    recording = ensure_admin_root_recording!(actor)
    return recording if RecordingStudioAccessible.authorized?(actor: actor, recording: recording, role: role)

    with_admin_root_access_management(actor) do
      if RecordingStudioAccessible.access_recordings_for(recording).none?
        result = RecordingStudioAccessible.bootstrap_owner_access!(recording: recording, actor: actor)
        raise result.error if result.failure?
        if role.to_sym == :admin ||
           RecordingStudioAccessible.authorized?(actor: actor, recording: recording, role: role)
          return recording
        end
      end

      manager = admin_root_manager_for(recording) || actor
      RecordingStudioAccessible.configuration.access_management_authorizer = ->(**) { true }
      result = RecordingStudioAccessible.grant_access(
        recording: recording,
        actor: actor,
        role: role,
        manager_actor: manager
      )
      raise result.error if result.failure?

      recording
    end
  end

  def revoke_admin_root_access!(actor)
    recording = RecordingStudioNotifications.configuration.resolve_admin_root
    return unless recording

    manager = admin_root_manager_for(recording)
    RecordingStudioAccessible.access_recordings_for_actor(recording: recording, actor: actor).each do |access_recording|
      with_admin_root_access_management(manager) do
        RecordingStudioAccessible.configuration.access_management_authorizer = ->(**) { true }
        result = RecordingStudioAccessible.revoke_access(
          recording: recording,
          access_recording: access_recording,
          manager_actor: manager,
          allow_last_admin_removal: true
        )
        raise result.error if result.failure?
      end
    end
  end

  def admin_root_manager_for(recording)
    RecordingStudioAccessible.access_recordings_for(recording).filter_map { |access_recording|
      access_recording.recordable&.actor
    }.find { |candidate|
      RecordingStudioAccessible.authorized?(actor: candidate, recording: recording, role: :edit)
    }
  end

  def with_admin_root_access_management(actor)
    previous_actor = Current.actor
    original_authorizer = RecordingStudioAccessible.configuration.access_management_authorizer
    Current.actor = actor
    yield
  ensure
    Current.actor = previous_actor
    RecordingStudioAccessible.configuration.access_management_authorizer = original_authorizer
  end
end

ActiveSupport::TestCase.include(AdminRootAccessHelper)
