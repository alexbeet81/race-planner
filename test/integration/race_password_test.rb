require "test_helper"

# The optional lock on top of the Share Link (#47). `teammate` is a second browser holding only the link.
class RacePasswordTest < ActionDispatch::IntegrationTest
  setup do
    @race = races(:one)
    @teammate = open_session
  end

  test "every route under a protected Race gives a link-only browser the prompt or a refusal, and changes nothing" do
    protect
    before = [ @race.reload.attributes, @race.drivers.count, @race.stints.count ]

    race_routes.each do |verb, path|
      @teammate.public_send(verb, path)
      assert_locked @teammate, "#{verb} #{path}"

      @teammate.public_send(verb, path, as: :json)
      assert_equal [ 403, "" ], [ @teammate.response.status, @teammate.response.body ], "#{verb} #{path} as JSON"
    end
    assert_equal before, [ @race.reload.attributes, @race.drivers.count, @race.stints.count ]
  end

  test "a query naming another Race doesn't get past the check" do
    protect
    @teammate.get race_url(@race, format: :json, race_id: races(:two).token)
    assert_equal 403, @teammate.response.status
    @teammate.get race_stints_url(@race), params: { race_id: races(:two).token, id: races(:two).token }
    assert_locked @teammate, "race_id in the query"
  end

  test "the Stint panel's frame shows the prompt as a whole page" do
    protect
    @teammate.get race_stint_url(@race, 1), headers: { "Turbo-Frame" => "stint_panel" }
    assert_locked @teammate, "frame"
    assert_match 'name="turbo-visit-control" content="reload"', @teammate.response.body
  end

  test "the password unlocks a browser for good; capitals, spaces and the dash don't matter" do
    password = protect
    assert_match(/\A[2-9a-hjkmnp-z]{4}-[2-9a-hjkmnp-z]{4}\z/, password)

    [ password, password.upcase, " #{password.delete("-").chars.join(" ")} " ].each do |typed|
      open_session do |browser|
        browser.post race_unlock_url(@race), params: { password: typed }
        browser.assert_redirected_to race_stints_url(@race)
        2.times { browser.get race_stints_url(@race) }
        browser.assert_select "h1", "Britcar 24h"
      end
    end
  end

  test "a wrong password says so and leaves the browser locked out" do
    protect
    [ { password: "wrong" }, { password: "" }, { password: { a: "1" } }, {} ].each do |typed|
      @teammate.post race_unlock_url(@race), params: typed
      assert_equal 422, @teammate.response.status
      @teammate.assert_select "[role=alert]", "That's not the password."
      assert_no_race_data @teammate, typed.to_s
    end
    @teammate.get race_stints_url(@race)
    assert_locked @teammate, "after wrong passwords"
  end

  test "tries are limited per Race, whichever browser makes them" do
    password = protect
    count_rate_limits do
      10.times { open_session.post race_unlock_url(@race), params: { password: "wrong" } }
      @teammate.post race_unlock_url(@race), params: { password: }
      assert_equal 429, @teammate.response.status
      @teammate.assert_select "[role=alert]", "Too many tries. Wait a minute and try again."

      @teammate.post race_unlock_url(races(:two))
      @teammate.assert_redirected_to race_stints_url(races(:two))
    end
  end

  test "a new password locks out every other browser but not the one that made it" do
    old = protect
    @teammate.post race_unlock_url(@race), params: { password: old }

    post race_password_url(@race)
    new = shown_password
    assert_not_equal old, new

    @teammate.get race_stints_url(@race)
    assert_locked @teammate, "after a new password"
    @teammate.post race_unlock_url(@race), params: { password: old }
    assert_equal 422, @teammate.response.status
    @teammate.post race_unlock_url(@race), params: { password: new }
    @teammate.assert_redirected_to race_stints_url(@race)
  end

  test "removing protection lets the link in again, and protecting it again makes a fresh password" do
    old = protect
    patch race_password_url(@race), params: { protected: "0" }
    get race_stints_url(@race)
    assert_select "#share_password", false
    @teammate.get race_stints_url(@race)
    assert_equal 200, @teammate.response.status

    assert_not_equal old, protect
  end

  test "turning protection on when a teammate just did keeps their password" do
    password = protect
    assert_equal password, protect
  end

  test "a protected Race is remembered only once it's unlocked" do
    password = protect
    @teammate.get race_stints_url(@race)
    @teammate.get root_url
    @teammate.assert_select "#your-races", false

    @teammate.post race_unlock_url(@race), params: { password: }
    @teammate.get root_url
    @teammate.assert_select "#your-races li", /Britcar 24h/
    @teammate.assert_select "#your-races li svg", false
  end

  test "a locked-out browser keeps the Race in its list, marked as locked" do
    @teammate.get race_stints_url(@race)
    protect
    @teammate.get root_url
    @teammate.assert_select "#your-races li", /Locked:\s+Britcar 24h/
    @teammate.assert_select "#your-races li svg"
  end

  test "the wizard's Share step has the modal, unprotected, and can turn the password on" do
    post races_url, params: { wizard: wizard_answers }
    share = response.location
    get share
    assert_select "dialog#share_dialog input[value='0'][checked]"

    patch race_password_url(Race.last), params: { protected: "1" }, headers: { "Referer" => share }
    assert_redirected_to share
    follow_redirect!
    assert_select "#share_password"
    assert_select "#share_button svg"
  end

  test "the password is encrypted in the database" do
    password = protect.delete("-")
    stored = Race.connection.select_value("SELECT password FROM races WHERE id = #{@race.id}")
    assert_not_includes stored, password
  end

  private

  # Turns protection on from this browser and returns the password its Share modal holds.
  def protect
    patch race_password_url(@race), params: { protected: "1" }
    shown_password
  end

  def shown_password
    get race_stints_url(@race)
    assert_response :success
    css_select("#share_password input[name=race_password]").first["value"]
  end

  # Every verb and path the router has under a Race, except the unlock action.
  def race_routes
    values = { race_id: @race.token, driver_id: drivers(:one).token }
    Rails.application.routes.routes.filter_map do |route|
      path = route.path.spec.to_s
      next unless path.match?(%r{\A/races/:(race_id|id)}) && route.defaults[:controller] != "unlocks"

      child = { "drivers" => drivers(:one).token, "time_of_day_periods" => @race.time_of_day_periods.first.token }
      id = path.include?(":race_id") ? child.fetch(route.defaults[:controller], "1") : @race.token
      [ route.verb.downcase, path.delete_suffix("(.:format)").gsub(/:(\w+)/) { values.fetch($1.to_sym, id) } ]
    end.tap { assert_operator it.size, :>, 25 }
  end

  def assert_locked(browser, what)
    assert_equal 403, browser.response.status, what
    browser.assert_select "h1", "This race is locked"
    assert_no_race_data browser, what
  end

  def assert_no_race_data(browser, what)
    [ @race.name, *@race.drivers.map(&:name) ].each { assert_not_includes browser.response.body, it, what }
  end

  # The test environment's cache keeps nothing, so rate limits never count; here they do.
  def count_rate_limits
    store, counts = ApplicationController.cache_store, ActiveSupport::Cache::MemoryStore.new
    store.define_singleton_method(:increment) { |*args, **options| counts.increment(*args, **options) }
    yield
  ensure
    store.singleton_class.remove_method(:increment)
  end
end
