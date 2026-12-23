require "test_helper"

# shortcut: Chrome 158+ rejects origin "*" in Capybara 3.40's reset!, so clear cookies (its default) instead.
# Delete once a Capybara release fixes reset!.
module ChromeClearStorageFallback
  def execute_cdp(cmd, params = {})
    super
  rescue Selenium::WebDriver::Error::InvalidArgumentError
    raise unless cmd == "Storage.clearDataForOrigin" && params[:origin] == "*"
    super("Network.clearBrowserCookies")
  end
end
Capybara::Selenium::Driver::ChromeDriver.prepend(ChromeClearStorageFallback)

# CI saves can take longer than Capybara's default 2 s; a check that is met still moves on at once.
Capybara.default_max_wait_time = 10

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

  private

  # Holds each page load (a GET of the Availability page) until the test calls window.loads[n]().
  def hold_page_loads
    page.execute_script(<<~JS)
      window.loads = []
      const fetch = window.fetch
      window.fetch = (...args) => (args[1]?.method || "GET") === "GET" && /availability(\\?|$)/.test(String(args[0]))
        ? new Promise((resolve) => window.loads.push(() => resolve(fetch(...args))))
        : fetch(...args)
    JS
  end
end
