# frozen_string_literal: true

module RecordingStudioNotifications
  # Routes `menu.json?count_only=1` to the poll controller. Opening the menu
  # stays on NotificationsController, which renders the dropdown HTML.
  class MenuPollConstraint
    def matches?(request)
      raw = request.query_parameters["count_only"]
      raw = request.params[:count_only] if raw.nil?
      ActiveModel::Type::Boolean.new.cast(raw)
    end
  end
end
