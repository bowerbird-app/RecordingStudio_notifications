# frozen_string_literal: true

module RecordingStudioNotifications
  module AdminRootAccess
    VIEW_ROLE = :view

    module_function

    def recording
      RecordingStudioNotifications.configuration.resolve_admin_root
    end

    def viewable?(actor)
      root = recording
      return false if actor.blank? || root.blank?
      return false unless accessible_authorized?

      RecordingStudioAccessible.authorized?(actor: actor, recording: root, role: VIEW_ROLE)
    rescue StandardError
      false
    end

    def recipients(root_recording = nil)
      root = root_recording.presence || recording
      return [] if root.blank?
      return [] unless accessible_actors?

      RecordingStudioAccessible.actors_with_access(recording: root, minimum_role: VIEW_ROLE)
                               .map(&:actor)
                               .uniq
    rescue StandardError
      []
    end

    def accessible_authorized?
      defined?(RecordingStudioAccessible) && RecordingStudioAccessible.respond_to?(:authorized?)
    end

    def accessible_actors?
      defined?(RecordingStudioAccessible) && RecordingStudioAccessible.respond_to?(:actors_with_access)
    end
  end
end
