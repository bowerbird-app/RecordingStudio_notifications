# frozen_string_literal: true

module RecordingStudioNotifications
  module Api
    class MemberAction
      def self.call(context)
        notification = Gate.visible_notification!(context, include_archived: include_archived?)
        notification.public_send(mutation)
        Serialize.notification(notification)
      end

      def self.include_archived?
        false
      end

      def self.mutation
        raise NotImplementedError, "#{name} must define mutation"
      end

      def self.id_contract
        {
          reject_unknown: false,
          fields: {
            id: {
              type: :string,
              required: true,
              description: ToolDescriptions::ID
            }
          }
        }
      end

      def self.openapi(title, description, response_description)
        ResponseSchemas.documented(
          {
            title: title,
            summary: title,
            description: description,
            tags: ["Notifications"]
          },
          response_description,
          ResponseSchemas::NOTIFICATION
        )
      end
    end

    class MarkRead < MemberAction
      TITLE = "Mark notification read"
      OPENAPI = openapi(
        TITLE,
        ToolDescriptions::MARK_READ,
        "The notification after it is marked read."
      ).freeze
      INPUT_CONTRACT = id_contract.freeze

      def self.mutation
        :mark_read!
      end
    end

    class MarkUnread < MemberAction
      TITLE = "Mark notification unread"
      OPENAPI = openapi(
        TITLE,
        ToolDescriptions::MARK_UNREAD,
        "The notification after it is marked unread."
      ).freeze
      INPUT_CONTRACT = id_contract.freeze

      def self.mutation
        :mark_unread!
      end
    end

    class Archive < MemberAction
      TITLE = "Archive notification"
      OPENAPI = openapi(
        TITLE,
        ToolDescriptions::ARCHIVE,
        "The notification after it is archived."
      ).freeze
      INPUT_CONTRACT = id_contract.freeze

      def self.mutation
        :archive!
      end
    end

    class Unarchive < MemberAction
      TITLE = "Unarchive notification"
      OPENAPI = openapi(
        TITLE,
        ToolDescriptions::UNARCHIVE,
        "The notification after it is put back in the inbox."
      ).freeze
      INPUT_CONTRACT = id_contract.freeze

      def self.mutation
        :unarchive!
      end

      def self.include_archived?
        true
      end
    end
  end
end
