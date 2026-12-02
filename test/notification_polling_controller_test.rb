# frozen_string_literal: true

require "test_helper"
require "open3"

class NotificationPollingControllerTest < Minitest::Test
  def test_bell_connect_skips_the_menu_and_the_first_open_loads_it
    script = File.expand_path("javascript/notification_polling_controller.test.mjs", __dir__)
    register = File.expand_path("javascript/register-stimulus.mjs", __dir__)
    output, status = Open3.capture2e("node", "--import", register, "--test", script)

    assert status.success?, output
  end
end
