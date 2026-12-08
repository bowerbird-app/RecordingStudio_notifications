# frozen_string_literal: true

module RecordingStudioNotifications
  # Unread-count poll for the bell. It does not render menu HTML.
  # Root-switch resolution is not a before_action here. When the page sends
  # the root it already resolved, the poll uses that root. Otherwise it
  # resolves inside the action, after authentication.
  class MenuPollsController < NotificationsController
    PROTECTED_BEFORE_ACTIONS = %i[
      authenticate_user!
      set_current_actor
      set_recipient
      verify_authenticity_token
    ].freeze

    skip_recording_studio_root_resolution only: :poll if respond_to?(:skip_recording_studio_root_resolution)

    # The count does not render a notice. Leave a pending flash for the next page.
    self.etaggers = etaggers.reject do |etagger|
      source, = etagger.source_location
      source&.end_with?("etag_with_flash.rb")
    end.freeze

    class << self
      def apply_skipped_before_actions!
        @applied_poll_skips ||= []
        RecordingStudioNotifications.configuration.menu_poll_skipped_before_actions.each do |name|
          next if @applied_poll_skips.include?(name)

          refuse_protected_poll_callback!(name)
          raise ArgumentError, "#{name} is not a before_action on the notification poll" unless before_action_defined?(name)

          skip_before_action name, only: :poll
          @applied_poll_skips << name
        end
      end

      private

      def refuse_protected_poll_callback!(name)
        return unless PROTECTED_BEFORE_ACTIONS.include?(name)

        raise ArgumentError, "#{name} stays on the notification poll"
      end

      def before_action_defined?(name)
        _process_action_callbacks.any? { |callback| callback.kind == :before && callback.filter == name }
      end
    end

    def poll
      return unless authorize_notifications!(recipient: @recipient)

      @inbox_scope = notifications_inbox_scope
      assign_poll_root
      freshness = Services::MenuPollFreshness.capture(scoped_notifications) { visible_notification?(_1) }
      return unless stale?(**poll_validators(freshness))

      render json: { unread_count: freshness.unread_count }
    end

    private

    def assign_poll_root
      return unless @inbox_scope == "current_root"

      requested = requested_poll_root
      if requested
        @current_notifications_root_recording = requested
        @current_root_recording = requested
        return
      end

      resolve_current_root_for_poll
      @current_root_recording = current_notifications_root_recording
    end

    def requested_poll_root
      root_id = params[:root_recording_id].to_s
      return if root_id.blank?
      return unless root_id.match?(/\A[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\z/i)

      recording = ::RecordingStudio::Recording.find_by(id: root_id)
      return unless recording
      return unless poll_root_visible?(recording)

      recording
    end

    def poll_root_visible?(recording)
      return true unless defined?(::RecordingStudioAccessible)
      return true unless ::RecordingStudioAccessible.respond_to?(:authorized?)

      ::RecordingStudioAccessible.authorized?(
        actor: current_notifications_actor,
        recording: recording,
        role: :view
      )
    end

    def resolve_current_root_for_poll
      return unless respond_to?(:resolve_recording_studio_root_switchable_current, true)

      resolve_recording_studio_root_switchable_current
    end

    def poll_validators(freshness)
      options = {
        etag: [
          @recipient.class.name,
          @recipient.id,
          @inbox_scope,
          @current_root_recording&.id,
          freshness.unread_count,
          freshness.latest_change_at&.utc&.iso8601(6)
        ],
        public: false,
        template: false
      }
      options[:last_modified] = freshness.latest_change_at if freshness.latest_change_at
      options
    end
  end
end
