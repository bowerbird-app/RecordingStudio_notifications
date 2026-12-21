# frozen_string_literal: true

module RecordingStudioNotifications
  module ChannelSelectHelper
    def notification_channel_select(type)
      html = render(channel_select_component(type))
      required_channels = registered_required_channels(type)
      return html if required_channels.empty?

      document = Nokogiri::HTML5.fragment(html.to_s)
      container = document.at_css("[data-flat-pack--select-target='chipsContainer']")
      required_channels.reverse_each do |channel|
        container.prepend_child(required_channel_chip_node(channel))
      end
      hide_channel_placeholder(document.at_css("[data-flat-pack--select-target='placeholder']"))
      document.to_html.html_safe
    end

    private

    def channel_select_component(type)
      FlatPack::Select::Component.new(
        name: "preferences[#{type.key}]",
        options: @channel_select_options.fetch(type.key),
        label: notifications_t("settings.channel"),
        placeholder: channel_select_placeholder(type),
        searchable: true,
        multiple: true,
        disabled: registered_optional_channels(type).empty?,
        value: @selected_channels.fetch(type.key),
        class: "w-full"
      )
    end

    def channel_select_placeholder(type)
      if registered_optional_channels(type).any?
        notifications_t("settings.placeholder_search")
      else
        notifications_t("settings.placeholder_required")
      end
    end

    def registered_optional_channels(type)
      RecordingStudioNotifications.configuration.registered_optional_channels_for(type)
    end

    def registered_required_channels(type)
      RecordingStudioNotifications.configuration.registered_required_channels_for(type)
    end

    def required_channel_chip_node(channel)
      tooltip = notifications_t("settings.required_channel_tooltip")
      label = notifications_t("channels.#{channel}", default: channel.to_s.humanize)
      chip = render(FlatPack::Chip::Component.new(text: label, size: :sm, removable: false))
      escaped = ERB::Util.html_escape(channel)
      markup = %(<span data-flat-pack--select-target="chip" data-value="#{escaped}" data-required-channel="#{escaped}">#{chip}</span>)
      node = Nokogiri::HTML5.fragment(markup).at_css("span")
      visual = node.element_children.find { |child| child.name == "span" }
      visual["class"] = [visual["class"], "rsn-required-channel-chip"].compact.join(" ")
      visual["data-tooltip"] = tooltip
      visual["aria-label"] = tooltip
      visual["tabindex"] = "0"
      node
    end

    def hide_channel_placeholder(placeholder)
      return if placeholder.nil?

      classes = placeholder["class"].to_s.split
      classes << "hidden" unless classes.include?("hidden")
      placeholder["class"] = classes.join(" ")
    end
  end
end
