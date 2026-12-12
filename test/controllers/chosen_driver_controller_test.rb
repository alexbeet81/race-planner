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
  test "the you cookie holds the Driver's token" do
    patch race_chosen_driver_url(races(:one)), params: { driver: drivers(:one).token }
    jar = ActionDispatch::Cookies::CookieJar.build(request, cookies.to_hash)
    assert_equal({ races(:one).token => drivers(:one).token }, jar.signed[:chosen_drivers])
  end

  test "an old cookie holding a database ID leaves the browser with no you" do
    jar = ActionDispatch::Cookies::CookieJar.build(ActionDispatch::TestRequest.create, {})
    jar.signed[:chosen_drivers] = { races(:one).token => drivers(:one).id }
    cookies[:chosen_drivers] = jar[:chosen_drivers]

    get race_stints_url(races(:one))
    assert_select "#driver option[selected]", 0 # "Just looking"
  end

  test "an integer ID is just looking" do
    patch race_chosen_driver_url(races(:one)), params: { driver: drivers(:one).id }
    get race_stints_url(races(:one))
    assert_select "#driver option[selected]", 0
  end
end
