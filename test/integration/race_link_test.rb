require "test_helper"

# ADR 0001: a Race and everything in it is reachable only through its Race Link token.
class RaceLinkTest < ActionDispatch::IntegrationTest
  setup do
    @race = races(:one)
    @other = races(:two)
  end

  test "new races get a long random token used in their URLs" do
    post races_url, params: { wizard: wizard_answers }
    race = Race.last

    assert_operator race.token.length, :>=, 24
    assert_redirected_to "/races/#{race.token}/share"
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
    get race_driver_url(@race, drivers(:one))
    assert_response :success

    get race_driver_url(@other, drivers(:one))
    assert_response :not_found
    patch race_driver_url(@other, drivers(:one)), params: { driver: { name: "Hijack" } }
    assert_response :not_found
  end

  test "child records have no URL outside a race" do
    get "/stints/#{stints(:one).id}/edit"
    assert_response :not_found
  end

  test "a driver from another race can't be attached" do
    assert_no_difference "Stint.count" do
      patch race_stint_url(@other, 9), params: { stint: { driver_id: drivers(:one).id } }
    end
    assert_no_difference "DriverAvailability.count" do
      post paint_race_driver_availabilities_url(@other), params: { driver_id: drivers(:one).id, status: "open", to: "2026-09-19T08:00:00Z" }
    end
    assert_response :not_found
  end
end
