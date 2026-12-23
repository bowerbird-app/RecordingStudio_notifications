# frozen_string_literal: true

module RecordingStudioNotifications
  module MenuSkeleton
    MENU_SKELETON_ROWS = [
      { title: "68%", body: "90%", time: "2.25rem" },
      { title: "54%", body: "88%", body_second: "62%", time: "2rem" },
      { title: "62%", body: "84%", body_second: "70%", time: "2.5rem" },
      { title: "58%", body: "80%", body_second: "52%", time: "2.25rem" },
      { title: "48%", body: "72%", time: "2rem" }
    ].freeze

    private

    def notification_menu_skeleton_available?
      defined?(FlatPack::Skeleton::Component) &&
        defined?(FlatPack::List::Component) &&
        defined?(FlatPack::List::Item)
    end

    def notification_menu_skeleton_list(limit:)
      rows = MENU_SKELETON_ROWS.first(notification_menu_skeleton_row_count(limit))
      render(FlatPack::List::Component.new(style: :plain, divider: true, spacing: :none)) do
        safe_join(rows.map { |widths| notification_menu_skeleton_row(widths) })
      end
    end

    def notification_menu_skeleton_row_count(limit)
      requested = limit.to_i
      requested = MENU_SKELETON_ROWS.size if requested <= 0
      [requested, MENU_SKELETON_ROWS.size].min
    end

    def notification_menu_skeleton_row(widths)
      render(FlatPack::List::Item.new(align: :start, class: "mb-0")) do
        content_tag(:div, class: "flex min-w-0 w-full flex-1 items-start") do
          safe_join([
                      notification_menu_skeleton_icon,
                      notification_menu_skeleton_copy(widths),
                      notification_menu_skeleton_time(widths)
                    ])
        end
      end
    end

    def notification_menu_skeleton_icon
      content_tag(:span, class: "mr-2 shrink-0") do
        notification_menu_skeleton_bar(variant: :text, size: :sm, width: "1.25rem", height: "1.25rem")
      end
    end

    def notification_menu_skeleton_copy(widths)
      bars = [
        notification_menu_skeleton_bar(variant: :text, size: :md, width: widths[:title]),
        notification_menu_skeleton_bar(variant: :text, size: :sm, width: widths[:body])
      ]
      bars << notification_menu_skeleton_bar(variant: :text, size: :sm, width: widths[:body_second]) if widths[:body_second]

      content_tag(:div, safe_join(bars), class: "min-w-0 flex-1 space-y-0.5")
    end

    def notification_menu_skeleton_time(widths)
      content_tag(:span, class: "ml-2 shrink-0") do
        notification_menu_skeleton_bar(variant: :text, size: :sm, width: widths[:time])
      end
    end

    def notification_menu_skeleton_bar(variant:, size:, width:, height: nil)
      render(
        FlatPack::Skeleton::Component.new(
          variant: variant,
          size: size,
          width: width,
          height: height,
          aria: { hidden: true }
        )
      )
    end
  end
end
