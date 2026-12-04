# frozen_string_literal: true

require "test_helper"
require "devise/test/integration_helpers"

class NotificationSeedInboxTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    load Rails.root.join("db/seeds.rb").to_s
    @admin = User.find_by!(email: "admin@admin.com")
    sign_in @admin
  end

  test "seeded inbox mixes types, icons, and read state" do
    get "/notifications"

    assert_response :success
    assert_includes response.body, "Riley mentioned you"
    assert_includes response.body, "Jo asked you to approve Getting Started needs a yes"
    assert_includes response.body, "Jo commented on Getting Started"
    assert_includes response.body, "Ada created Getting Started"
    assert_includes response.body, "Workspace change"
    assert_includes response.body, "Page comment"
    assert_includes response.body, "Page created"
    assert_includes response.body, "Heads up: maintenance at System maintenance"
    refute_includes response.body, "System announcement 50"

    %w[at-symbol check-circle chat-bubble-left-ellipsis document-text bell exclamation-triangle].each do |icon|
      markup = FlatPack::Heroicons.fetch("outline", icon)
      assert markup, "expected outline SVG for #{icon}"
      assert_includes response.body, markup
    end
    refute_includes response.body, "data-flat-pack--icon-name-value"

    assert_includes response.body, "absolute -left-1.5 -top-1.5 h-3 w-3 rounded-full bg-red-600"
    refute_includes response.body, "fp-red-dot"
    assert_includes response.body, ">Clear all</span>"
  end
end
