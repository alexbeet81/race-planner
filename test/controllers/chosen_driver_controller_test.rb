require "test_helper"

class ChosenDriverControllerTest < ActionDispatch::IntegrationTest
  test "remembers this browser's Driver per Race" do
    patch race_chosen_driver_url(races(:one)), params: { driver: drivers(:one).token }
    assert_redirected_to race_stints_url(races(:one))

    get race_stints_url(races(:one))
    assert_select "#driver option[selected]", "Alex"
    get race_stints_url(races(:two))
    assert_select "#driver option[selected]", 0 # "Just looking"
  end

  test "a Driver of another Race is just looking" do
    patch race_chosen_driver_url(races(:one)), params: { driver: drivers(:two).token }

    get race_stints_url(races(:one))
    assert_select "#driver option[selected]", 0 # "Just looking"
  end
end

class ChosenDriverCookieTest < ActionDispatch::IntegrationTest
  def remember_signed(tokens)
    jar = ActionDispatch::TestRequest.create.cookie_jar
    jar.signed[:chosen_drivers] = { value: tokens }
    cookies[:chosen_drivers] = jar[:chosen_drivers]
  end

  test "the you cookie holds the Driver's token" do
    patch race_chosen_driver_url(races(:one)), params: { driver: drivers(:one).token }
    jar = ActionDispatch::Cookies::CookieJar.build(request, cookies.to_hash)
    assert_equal({ races(:one).token => drivers(:one).token }, jar.encrypted[:chosen_drivers])
  end

  test "an old cookie holding a database ID leaves the browser with no you" do
    remember_signed races(:one).token => drivers(:one).id

    get race_stints_url(races(:one))
    assert_select "#driver option[selected]", 0 # "Just looking"
  end

  test "an old signed cookie still names this browser's Driver, and is encrypted on the first visit" do
    remember_signed races(:one).token => drivers(:one).token

    get race_stints_url(races(:one))
    assert_select "#driver option[selected]", "Alex"
    jar = ActionDispatch::Cookies::CookieJar.build(request, cookies.to_hash)
    assert_equal({ races(:one).token => drivers(:one).token }, jar.encrypted[:chosen_drivers])
  end

  test "a full cookie still fits, dropping the oldest" do
    remember_signed Array.new(40) { [ Race.generate_unique_secure_token, Driver.generate_unique_secure_token ] }.to_h
    patch race_chosen_driver_url(races(:one)), params: { driver: drivers(:one).token }

    jar = ActionDispatch::Cookies::CookieJar.build(request, cookies.to_hash)
    assert_equal ApplicationController::CHOSEN_DRIVERS_CAP, jar.encrypted[:chosen_drivers].size
    assert_equal races(:one).token, jar.encrypted[:chosen_drivers].keys.last
    assert_operator Rack::Utils.escape(cookies[:chosen_drivers]).size, :<, 4000
  end

  test "an integer ID is just looking" do
    patch race_chosen_driver_url(races(:one)), params: { driver: drivers(:one).id }
    get race_stints_url(races(:one))
    assert_select "#driver option[selected]", 0
  end
end
