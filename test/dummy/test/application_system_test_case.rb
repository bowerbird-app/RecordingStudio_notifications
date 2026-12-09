# frozen_string_literal: true

require "test_helper"

# Capybara 3.40 clears every origin on reset with Storage.clearDataForOrigin origin "*".
# Chrome 158 and later reject "*" (invalid argument: * is not a valid URL). Chrome 157
# still accepts it, which is why the same test passes locally and fails in CI.
# Send the Capybara server origin instead. There is no released Capybara with this fix.
module ChromeResetClearsAppOrigin
  private

  def execute_cdp(cmd, params = {})
    params = params.merge(origin: capybara_server_origin) if wildcard_storage_clear?(cmd, params)
    super(cmd, params)
  end

  def wildcard_storage_clear?(cmd, params)
    cmd == "Storage.clearDataForOrigin" && params[:origin] == "*"
  end

  def capybara_server_origin
    origin = Capybara.current_session.server&.base_url.to_s
    raise "Capybara server origin is missing" if origin.empty? || origin == "*"

    origin
  end
end

Capybara::Selenium::Driver::ChromeDriver.prepend(ChromeResetClearsAppOrigin)

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  driven_by :selenium, using: :headless_chrome, screen_size: [1400, 1400] do |options|
    options.add_argument("--headless=new")
    options.add_argument("--no-sandbox")
    options.add_argument("--disable-dev-shm-usage")
    options.add_argument("--disable-gpu")
  end

  include Warden::Test::Helpers

  setup do
    Warden.test_mode!
  end

  teardown do
    Warden.test_reset!
  end
end
