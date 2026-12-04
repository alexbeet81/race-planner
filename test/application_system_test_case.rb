require "test_helper"

# shortcut: Chrome 158+ rejects origin "*" in Capybara 3.40's reset! (Storage.clearDataForOrigin),
# erroring every system test on teardown. Fall back to clearing cookies, the only storage Capybara clears
# by default. Delete this once a Capybara release fixes reset!.
module ChromeClearStorageFallback
  def execute_cdp(cmd, params = {})
    super
  rescue Selenium::WebDriver::Error::InvalidArgumentError
    raise unless cmd == "Storage.clearDataForOrigin" && params[:origin] == "*"
    super("Network.clearBrowserCookies")
  end
end
Capybara::Selenium::Driver::ChromeDriver.prepend(ChromeClearStorageFallback)

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  if ENV["CAPYBARA_SERVER_PORT"]
    # Inside the devcontainer: drive the browser in the selenium service, which loads the app from this container.
    served_by host: "rails-app", port: ENV["CAPYBARA_SERVER_PORT"]

    driven_by :selenium, using: :headless_chrome, screen_size: [ 1400, 1400 ], options: {
      browser: :remote,
      url: "http://#{ENV["SELENIUM_HOST"]}:4444"
    }
  else
    driven_by :selenium, using: :headless_chrome, screen_size: [ 1400, 1400 ]
  end
end
