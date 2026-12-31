# frozen_string_literal: true

return unless defined?(RecordingStudioApi)

RecordingStudioApi.configure do |config|
  config.admin_root_recordable_type_names = ["AdminRoot"]
  config.rate_limit_oauth_enabled = false
  config.rate_limit_api_pre_auth_enabled = false
  config.rate_limit_api_enabled = false
  config.rate_limit_fail_closed = false
  # Public keys belong to workspace roots. API 1.26 requires a root type
  # and dropped api_management_authorization_required.
  config.root_type = "Workspace"
end

Rails.application.config.to_prepare do
  RecordingStudioApi::AdminApi
end
