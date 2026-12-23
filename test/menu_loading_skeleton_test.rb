# frozen_string_literal: true

require "test_helper"

class MenuLoadingSkeletonTest < Minitest::Test
  def test_loading_state_uses_flatpack_skeleton_rows
    polling = File.read(
      File.expand_path("../app/helpers/recording_studio_notifications/menu_polling.rb", __dir__)
    )
    skeleton = File.read(
      File.expand_path("../app/helpers/recording_studio_notifications/menu_skeleton.rb", __dir__)
    )

    assert_includes polling, "include MenuSkeleton"
    assert_includes skeleton, "FlatPack::Skeleton::Component"
    assert_includes skeleton, "FlatPack::List::Component"
    assert_includes skeleton, "style: :plain, divider: true"
    assert_includes polling, 'Copy.t("menu.loading")'
    assert_includes polling, 'role: "status"'
    assert_includes polling, "aria: { busy: true }"
    assert_includes polling, "notification_menu_loading_fallback"
    refute_includes polling, "FlatPack::Spinner::Component.new(size: :md, label: Copy.t(\"menu.loading\"))"
  end

  def test_async_menu_passes_limit_into_the_loading_state
    source = File.read(
      File.expand_path("../app/helpers/recording_studio_notifications/menu_helper.rb", __dir__)
    )

    assert_includes source, "notification_menu_loading_state(limit: limit)"
    assert_includes source, "limit: limit"
  end
end
