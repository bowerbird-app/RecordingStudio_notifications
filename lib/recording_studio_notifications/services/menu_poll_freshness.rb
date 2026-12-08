# frozen_string_literal: true

module RecordingStudioNotifications
  module Services
    # Unread count and the newest change for one actor's menu poll.
    # The poll turns this into an ETag and Last-Modified.
    class MenuPollFreshness
      Result = Data.define(:unread_count, :latest_change_at)

      def self.capture(relation, &)
        new(relation).capture(&)
      end

      def initialize(relation)
        @relation = relation
      end

      def capture(&)
        if InboxScope.authorized_root_recording_ids_supported?
          Result.new(
            unread_count: InboxScope.unread_count(@relation),
            latest_change_at: @relation.except(:order).maximum(:updated_at)
          )
        else
          rows = InboxScope.rows(@relation, &)
          Result.new(
            unread_count: rows.count(&:unread?),
            latest_change_at: rows.filter_map(&:updated_at).max
          )
        end
      end
    end
  end
end
