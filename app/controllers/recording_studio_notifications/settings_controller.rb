# frozen_string_literal: true

module RecordingStudioNotifications
  class SettingsController < ApplicationController
    helper_method :channel_configurable?, :cadence_selectable?, :rollup_delivery_enabled?,
                  :cadence_option_label, :notification_setting_summary, :channel_enabled?,
                  :registered_available_channels, :registered_optional_channels, :registered_required_channels,
                  :effective_cadence, :channel_checkbox_arguments, :cadence_choices,
                  :notification_settings_groups_id, :notification_setting_modal_id, :notification_setting_frame_id

    before_action :set_recipient
    before_action :authorize_settings
    before_action :set_notification_type, only: %i[edit update]

    def show
      @notification_type_groups = grouped_notification_types
      load_preferences
    end

    def edit
      load_preferences
      render :modal, layout: false if turbo_frame_request?
    end

    def update
      ApplicationRecord.transaction do
        save_channels!
        save_cadence!
      end

      if turbo_frame_request?
        @notification_type_groups = grouped_notification_types
        load_preferences
        render turbo_stream: notification_setting_saved_streams
      else
        redirect_to settings_path, notice: preferences_updated_message
      end
    rescue ActiveRecord::RecordInvalid, ArgumentError
      load_preferences
      flash.now[:alert] = Copy.t(
        "flashes.preferences_failed",
        default: "Notification preferences could not be updated."
      )
      if turbo_frame_request?
        render :modal, layout: false, status: :unprocessable_entity
      else
        render :edit, status: :unprocessable_entity
      end
    end

    def reset
      Preference.reset!(
        recipient: @recipient,
        notification_types: configurable_notification_types
      )

      redirect_to settings_path,
                  notice: Copy.t("flashes.preferences_reset", default: "Notification settings reset.")
    end

    def channel_configurable?(type)
      registered_available_channels(type).present? &&
        (registered_optional_channels(type).any? || registered_required_channels(type).any?)
    end

    def cadence_selectable?(type)
      rollup_delivery_enabled? && type.required_cadence.nil? && type.allowed_cadences.size > 1
    end

    def rollup_delivery_enabled?
      RecordingStudioNotifications.configuration.rollup_delivery_enabled
    end

    def cadence_option_label(cadence)
      Copy.t("cadences.#{cadence}", default: cadence.to_s.humanize)
    end

    def channel_enabled?(type, channel)
      preferences = @channel_preferences || {}
      preferences.fetch([type.key, channel]) do
        RecordingStudioNotifications.configuration.effective_default_channels_for(type).include?(channel)
      end
    end

    def notification_setting_summary(type)
      labels = active_channel_labels(type)
      channels = labels.join(", ").presence || Copy.t("channels.none", default: "None")
      summary = frequency_shown?(type) ? "#{channels} · #{cadence_option_label(effective_cadence(type))}" : channels
      String.new(summary.to_s)
    end

    def registered_available_channels(type)
      RecordingStudioNotifications.configuration.registered_available_channels_for(type)
    end

    def registered_optional_channels(type)
      RecordingStudioNotifications.configuration.registered_optional_channels_for(type)
    end

    def registered_required_channels(type)
      RecordingStudioNotifications.configuration.registered_required_channels_for(type)
    end

    def effective_cadence(type)
      return type.required_cadence if type.required_cadence.present?

      stored = @cadence_preferences&.[](type.key)
      stored.presence || type.default_cadence
    end

    def channel_checkbox_arguments(type, channel, required:)
      arguments = {
        name: required ? "required_channels[]" : "channels[]",
        value: channel.to_s,
        checked: required || channel_enabled?(type, channel),
        disabled: required,
        label: Copy.t("channels.#{channel}", default: channel.to_s.humanize)
      }
      arguments[:help_text] = Copy.t("settings.required_channel_tooltip") if required
      arguments
    end

    def cadence_choices(type)
      type.allowed_cadences.map { |cadence| [cadence_option_label(cadence), cadence.to_s] }
    end

    def notification_settings_groups_id
      "notification-settings-groups"
    end

    def notification_setting_modal_id(type)
      "notification-setting-#{type.key}"
    end

    def notification_setting_frame_id(type)
      FlatPack::Modal::Component.screen_frame_id(notification_setting_modal_id(type))
    end

    private

    def set_recipient
      @recipient = current_notifications_actor
      head :unauthorized unless @recipient
    end

    def authorize_settings
      authorize_preferences!(recipient: @recipient)
    end

    def set_notification_type
      @notification_type = editable_notification_type
      head :not_found if @notification_type.nil?
    end

    def editable_notification_type
      type = RecordingStudioNotifications.notification_types[params[:type_key]]
      return if type.nil? || type.key == :generic
      return unless type.visible_to?(@recipient)
      return unless configurable?(type)

      type
    rescue ArgumentError
      nil
    end

    def configurable?(type)
      channel_configurable?(type) ||
        (rollup_delivery_enabled? && (cadence_selectable?(type) || type.required_cadence.present?))
    end

    def grouped_notification_types
      configurable_notification_types
        .group_by { |type| notification_type_category(type) }
        .sort_by { |category, _types| category.to_s }
        .to_h
    end

    def configurable_notification_types
      RecordingStudioNotifications.notification_types.values.select do |type|
        next false if type.key == :generic
        next false unless type.visible_to?(@recipient)

        configurable?(type)
      end
    end

    def notification_type_category(type)
      return type.category if type.respond_to?(:category) && type.category.present?

      :general
    end

    def load_preferences
      @channel_preferences = {}
      @cadence_preferences = {}
      return unless @recipient

      Preference.for_recipient(@recipient).each do |preference|
        if preference.channel.blank?
          @cadence_preferences[preference.notification_type.to_sym] = preference.cadence&.to_sym
        else
          @channel_preferences[[preference.notification_type.to_sym, preference.channel.to_sym]] = preference.enabled?
        end
      end
    end

    def active_channel_labels(type)
      required = registered_required_channels(type)
      registered_available_channels(type).filter_map do |channel|
        next unless required.include?(channel) || channel_enabled?(type, channel)

        Copy.t("channels.#{channel}", default: channel.to_s.humanize)
      end
    end

    def frequency_shown?(type)
      cadence_selectable?(type) || (rollup_delivery_enabled? && type.required_cadence.present?)
    end

    def save_channels!
      return unless params.key?(:channels)

      selected = Array(params[:channels]).map(&:to_s).reject(&:blank?)
      registered_optional_channels(@notification_type).each do |channel|
        Preference.set!(
          recipient: @recipient,
          notification_type: @notification_type.key,
          channel: channel,
          enabled: selected.include?(channel.to_s)
        )
      end
    end

    def preferences_updated_message
      Copy.t("flashes.preferences_updated", default: "Notification preferences updated.")
    end

    def notification_setting_saved_streams
      [
        turbo_stream.replace(
          notification_settings_groups_id,
          render_to_string(partial: "groups")
        ),
        turbo_stream.flat_pack_modal_close(
          notification_setting_modal_id(@notification_type),
          toast: { text: preferences_updated_message, style: :success }
        )
      ]
    end

    def save_cadence!
      return unless cadence_selectable?(@notification_type)

      cadence = params[:cadence].to_s.strip
      return if cadence.blank?

      Preference.set_cadence!(
        recipient: @recipient,
        notification_type: @notification_type.key,
        cadence: cadence
      )
    end
  end
end
