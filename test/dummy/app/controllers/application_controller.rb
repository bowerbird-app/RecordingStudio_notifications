class ApplicationController < ActionController::Base
  include RecordingStudio::RootSwitchable::ControllerSupport

  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  layout :application_layout

  before_action :authenticate_user!
  before_action :set_current_actor
  before_action :set_current_impersonator
  before_action :prepare_signed_in_page

  private

  def application_layout
    devise_controller? ? "application" : "flat_pack_sidebar"
  end

  def set_current_actor
    Current.actor = current_user
  end

  def set_current_impersonator
    return unless session[:impersonator_user_id].present?

    Current.impersonator = User.find_by(id: session[:impersonator_user_id])
  end

  # Page chrome for signed-in screens. The unread poll skips this callback.
  def prepare_signed_in_page
    response.set_header("X-Recording-Studio-Page-Work", "1")
  end
end
