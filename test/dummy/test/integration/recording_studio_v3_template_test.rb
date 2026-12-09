# frozen_string_literal: true

require "test_helper"

class RecordingStudioV3TemplateTest < ActiveSupport::TestCase
  test "dummy app loads root switchable config and controller support" do
    assert_equal [ "all_workspaces", "admin_root" ], RecordingStudioRootSwitchable.configuration.scopes.keys
    assert_equal "flat_pack_sidebar", RecordingStudioRootSwitchable.configuration.layout.call(controller: nil)
    assert_includes ApplicationController.ancestors, RecordingStudio::RootSwitchable::ControllerSupport
  end

  test "dummy authorizes a write when an actor is present" do
    authorizer = RecordingStudio.configuration.authorize_write

    assert authorizer
    refute RecordingStudio.configuration.allow_unauthorized_writes
    assert authorizer.call(actor: User.new, root_recording: nil, action: "created")
    refute authorizer.call(actor: nil, root_recording: nil, action: "created")
  end

  test "dummy admin layout uses Recording Studio's default layout" do
    assert_nil RecordingStudioAdmin.configuration.layout
    refute RecordingStudioAdmin.configuration.respond_to?(:engine_layout)
  end

  test "dummy app validates v3 recordable declarations" do
    assert RecordingStudio.validate_recordable_declarations!
    assert_equal [ "Workspace", "AdminRoot" ], RecordingStudio.root_recordable_types
    assert_equal [ "Workspace", "Folder" ], RecordingStudio.allowed_parent_types_for("Page")
  end

  test "dummy app schema includes accessible integration tables" do
    connection = ActiveRecord::Base.connection
    role = connection.columns(:recording_studio_accesses).find { |column| column.name == "role" }

    assert connection.column_exists?(:recording_studio_recordings, :root_recording_id)
    assert connection.table_exists?(:recording_studio_accesses)
    assert connection.table_exists?(:recording_studio_access_invitations)
    assert connection.table_exists?(:recording_studio_access_constraints)
    assert connection.table_exists?(:recording_studio_access_rules)
    assert connection.column_exists?(:recording_studio_accesses, :depends_on_recording_id)
    assert connection.column_exists?(:recording_studio_api_api_clients, :owner_type)
    assert connection.column_exists?(:recording_studio_api_api_clients, :owner_id)
    assert_equal :string, role.type
    refute connection.table_exists?(:recording_studio_access_boundaries)
    refute connection.table_exists?(:recording_studio_device_sessions)
    api_config = File.read(Rails.root.join("config/recording_studio_api.yml"))
    assert_includes api_config, "timeout: 5"
  end

  test "Gemfiles pin Recording Studio to ~> 7.8, Accessible to ~> 0.58, Commentable to v0.12.1, and Admin to ~> 2.20" do
    root_gemfile = File.read(Rails.root.join("../../Gemfile"))
    dummy_gemfile = File.read(Rails.root.join("Gemfile"))

    assert_includes root_gemfile, 'gem "recording_studio", "~> 7.8", github: "bowerbird-app/RecordingStudio", tag: "v7.8.0"'
    assert_includes dummy_gemfile, 'gem "recording_studio", "~> 7.8", github: "bowerbird-app/RecordingStudio", tag: "v7.8.0"'
    assert_includes root_gemfile, 'gem "flat_pack", "~> 0.2", github: "bowerbird-app/flatpack", tag: "v0.2.33"'
    assert_includes dummy_gemfile, 'gem "flat_pack", "~> 0.2", github: "bowerbird-app/flatpack", tag: "v0.2.33"'
    refute_match(/ref: "1fcbafe/, root_gemfile)
    refute_match(/ref: "1fcbafe/, dummy_gemfile)
    assert_includes root_gemfile, 'gem "view_component", "~> 4.19"'
    assert_includes dummy_gemfile, 'gem "view_component", "~> 4.19"'
    assert_includes root_gemfile, 'gem "recording_studio_accessible", "~> 0.58", github: "bowerbird-app/RecordingStudio_accessible", tag: "v0.58.0"'
    assert_includes dummy_gemfile, 'gem "recording_studio_accessible", "~> 0.58", github: "bowerbird-app/RecordingStudio_accessible", tag: "v0.58.0"'
    assert_includes dummy_gemfile, 'gem "recording_studio_commentable", github: "bowerbird-app/RecordingStudio_commentable", tag: "v0.12.1"'
    assert_includes dummy_gemfile, 'gem "recording_studio_admin", "~> 2.20", github: "bowerbird-app/RecordingStudio_admin", tag: "v2.20.0"'
    assert_includes dummy_gemfile, 'gem "recording_studio_root_switchable", "~> 0.17", github: "bowerbird-app/RecordingStudio_root_switchable", tag: "v0.17.0"'
    assert_includes root_gemfile, 'gem "recording_studio_trashable", "~> 1.3", github: "bowerbird-app/RecordingStudio_trashable", tag: "v1.3.0"'
    assert_includes dummy_gemfile, 'gem "recording_studio_trashable", "~> 1.3", github: "bowerbird-app/RecordingStudio_trashable", tag: "v1.3.0"'
    assert_includes root_gemfile, 'gem "recording_studio_metrics", "~> 0.10", github: "bowerbird-app/RecordingStudio_metrics", tag: "v0.10.0"'
    assert_includes dummy_gemfile, 'gem "recording_studio_metrics", "~> 0.10", github: "bowerbird-app/RecordingStudio_metrics", tag: "v0.10.0"'
    assert_includes dummy_gemfile, "gem \"recording_studio_notifications_email\",\n    github: \"bowerbird-app/RecordingStudio_notifications_email\", tag: \"v0.5.4\""
    assert_includes dummy_gemfile, 'gem "recording_studio_cache", "~> 0.8", github: "bowerbird-app/RecordingStudio_cache", tag: "v0.8.0"'
    assert_includes dummy_gemfile, 'gem "recording_studio_internationalization", github: "bowerbird-app/RecordingStudio_Internationalization", tag: "v0.3.1"'
    assert_includes root_gemfile, 'gem "recording_studio_api", "~> 1.21", github: "bowerbird-app/RecordingStudio_api", tag: "v1.21.2"'
    assert_includes dummy_gemfile, 'gem "recording_studio_api", "~> 1.21", github: "bowerbird-app/RecordingStudio_api", tag: "v1.21.2"'
    assert_includes root_gemfile, 'gem "recording_studio_logs", "~> 0.9", github: "bowerbird-app/RecordingStudio_logs", tag: "v0.9.0"'
    assert_includes dummy_gemfile, 'gem "recording_studio_logs", "~> 0.9", github: "bowerbird-app/RecordingStudio_logs", tag: "v0.9.0"'
    assert_includes root_gemfile, 'gem "recording_studio_moveable", "~> 6.1", github: "bowerbird-app/RecordingStudio_moveable", tag: "v6.1.0"'
    assert_includes dummy_gemfile, 'gem "recording_studio_moveable", "~> 6.1", github: "bowerbird-app/RecordingStudio_moveable", tag: "v6.1.0"'
    assert_includes root_gemfile, 'gem "recording_studio_icons", "~> 0.5", github: "bowerbird-app/RecordingStudio_icons", tag: "v0.5.0"'
    assert_includes dummy_gemfile, 'gem "recording_studio_icons", "~> 0.5", github: "bowerbird-app/RecordingStudio_icons", tag: "v0.5.0"'
    assert_includes dummy_gemfile, 'gem "simplecov", "~> 0.22"'
  end

  test "dummy seeds use v3 hierarchy idempotently and restore current actor" do
    Current.actor = nil

    load Rails.root.join("db/seeds.rb").to_s

    workspace = Workspace.find_by!(name: "Studio Workspace")
    accessible_workspace = Workspace.find_by!(name: "Client Workspace")
    private_workspace = Workspace.find_by!(name: "Private Workspace")
    folder = Folder.find_by!(name: "Product Docs")
    page = Page.find_by!(title: "Getting Started")
    root_recording = RecordingStudio::Recording.find_by!(recordable: workspace)
    accessible_root_recording = RecordingStudio::Recording.find_by!(recordable: accessible_workspace)
    private_root_recording = RecordingStudio::Recording.find_by!(recordable: private_workspace)
    admin_root_recording = RecordingStudio::Recording.find_by!(recordable: AdminRoot.first!)
    folder_recording = RecordingStudio::Recording.find_by!(recordable: folder)
    page_recording = RecordingStudio::Recording.find_by!(recordable: page)

    assert_nil Current.actor
    assert_nil root_recording.parent_recording_id
    assert_nil accessible_root_recording.parent_recording_id
    assert_nil private_root_recording.parent_recording_id
    assert_equal root_recording, folder_recording.parent_recording
    assert_equal root_recording, folder_recording.root_recording
    assert_equal folder_recording, page_recording.parent_recording
    assert_equal root_recording, page_recording.root_recording
    assert_equal 3, Workspace.count

    admin = User.find_by!(email: "admin@admin.com")
    commenter = User.find_by!(email: "commenter@commenter.com")
    private_user = User.find_by!(email: "private@private.com")

    assert_equal "edit", RecordingStudioAccessible.role_for(actor: admin, recording: root_recording).to_s
    assert_equal "edit", RecordingStudioAccessible.role_for(actor: commenter, recording: root_recording).to_s
    assert_equal "edit", RecordingStudioAccessible.role_for(actor: admin, recording: accessible_root_recording).to_s
    assert_equal "admin", RecordingStudioAccessible.role_for(actor: admin, recording: admin_root_recording).to_s
    assert_equal "admin", RecordingStudioAccessible.role_for(actor: private_user, recording: private_root_recording).to_s
    assert(RecordingStudio::Access.distinct.pluck(:role).all? { |role| role.is_a?(String) })

    seeded = RecordingStudioNotifications::Notification.where(recipient: admin)
    types = seeded.distinct.pluck(:notification_type).sort

    assert_equal %w[approval_requested mention page_comment page_created system_announcement workspace_change], types
    assert seeded.unread.exists?
    assert seeded.where.not(read_at: nil).exists?
    refute seeded.where("params ->> 'text' LIKE ?", "System announcement %").exists?

    assert_no_difference -> { User.count } do
      assert_no_difference -> { RecordingStudio::Recording.count } do
        load Rails.root.join("db/seeds.rb").to_s
      end
    end
    assert_nil Current.actor
  ensure
    Current.actor = nil
  end
end
