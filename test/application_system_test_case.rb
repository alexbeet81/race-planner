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

  # Holds the answer to each request (already handled by the server) until the test calls window.answers[n]().
  def hold_answers(method, path)
    page.execute_script(<<~JS)
      window.answers = []
      const fetch = window.fetch
      window.fetch = async (...args) => {
        const response = await fetch(...args)
        if ((args[1]?.method || "GET") === "#{method}" && String(args[0]).includes("#{path}")) await new Promise((resolve) => window.answers.push(resolve))
        return response
      }
    JS
  end

  def release_answers = page.execute_script("window.answers.forEach((answer) => answer())")

  # Waits until `count` answers are held.
  def assert_answers_held(count)
    deadline = Time.current + Capybara.default_max_wait_time
    sleep 0.05 until page.evaluate_script("window.answers.length") >= count || Time.current > deadline
    assert_equal count, page.evaluate_script("window.answers.length")
  end

  # A change made by the test itself reaches the page only once it listens.
  def assert_live = assert_selector("turbo-cable-stream-source[connected]", visible: :all)

  # Fails if the block loads a page: anew, or fetched and morphed in place by Turbo.
  def assert_no_page_load
    page.execute_script("window.pageLoads = 0; document.addEventListener('turbo:visit', () => window.pageLoads++)")
    yield
    assert_equal 0, page.evaluate_script("window.pageLoads")
  end
end
