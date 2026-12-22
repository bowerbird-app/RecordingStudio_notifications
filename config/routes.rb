# frozen_string_literal: true

require "recording_studio_notifications/menu_poll_constraint"

RecordingStudioNotifications::Engine.routes.draw do
  resource :settings, only: :show do
    post :reset
  end

  resources :notification_settings,
            only: %i[edit update],
            path: "settings",
            param: :type_key,
            controller: "settings"

  get "unsubscribe/:notification_type/:channel", to: "unsubscribes#show", as: :unsubscribe
  post "unsubscribe/:notification_type/:channel", to: "unsubscribes#update"

  resources :notifications, only: %i[index show] do
    collection do
      get :menu, to: "menu_polls#poll", constraints: RecordingStudioNotifications::MenuPollConstraint.new, as: :menu_poll
      get :menu
      get "groups/:group_id/page", action: :group_page, as: :group_page
      patch :clear_all
    end

    member do
      get :open
      patch :mark_read
      patch :mark_unread
      patch :archive
      patch :unarchive
    end
  end

  root "notifications#index"
end
