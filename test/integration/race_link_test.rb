require "test_helper"

# ADR 0001: a Race and everything in it is reachable only through its Race Link token.
class RaceLinkTest < ActionDispatch::IntegrationTest
  setup do
    @race = races(:one)
    @other = races(:two)
  end

  test "new races get a long random token used in their URLs" do
    post races_url, params: { race: race_settings }
    race = Race.last

    assert_operator race.token.length, :>=, 24
    assert_redirected_to "/races/#{race.token}/stints"
  end

  test "a race's integer id is not a link" do
    get "/races/#{@race.id}/stints"
    assert_response :not_found
  end

  test "an unknown token is not found" do
    get "/races/nosuchtokennosuchtoken00/edit"
    assert_response :not_found
  end

  test "child pages exist only under their own race's token" do
    get edit_race_stint_url(@race, stints(:one))
    assert_response :success

    get edit_race_stint_url(@other, stints(:one))
    assert_response :not_found
    patch race_driver_url(@other, drivers(:one)), params: { driver: { name: "Hijack" } }
    assert_response :not_found
    get edit_race_driver_availability_url(@other, driver_availabilities(:one))
    assert_response :not_found
  end

  test "child records have no URL outside a race" do
    get "/stints/#{stints(:one).id}/edit"
    assert_response :not_found
  end

  test "a driver from another race can't be attached" do
    assert_no_difference "Stint.count" do
      post race_stints_url(@other), params: { stint: { number: 9, driver_id: drivers(:one).id } }
    end
    assert_no_difference "DriverAvailability.count" do
      post race_driver_availabilities_url(@other), params: { driver_availability: {
        driver_id: drivers(:one).id, window_start_at: "2026-04-10 20:00", window_end_at: "2026-04-10 20:30" } }
    end
  end
end
