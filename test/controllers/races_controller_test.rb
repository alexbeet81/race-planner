require "test_helper"

class RacesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @race = races(:one)
  end

  test "should get index" do
    get races_url
    assert_response :success
  end

  test "should get new" do
    get new_race_url
    assert_response :success
  end

  test "should create race" do
    assert_difference("Race.count") do
      post races_url, params: { race: race_settings }
    end

    assert_redirected_to race_stints_url(Race.last)
  end

  test "should redirect show to stints" do
    get race_url(@race)
    assert_redirected_to race_stints_url(@race)
  end

  test "should get edit" do
    get edit_race_url(@race)
    assert_response :success
  end

  test "should update race" do
    patch race_url(@race), params: { race: { name: "Spa 24h" } }
    assert_redirected_to edit_race_url(@race)
    assert_equal "Spa 24h", @race.reload.name
  end

  test "should destroy race with drivers, stints and availability" do
    assert_difference({ "Race.count" => -1, "Driver.count" => -1, "Stint.count" => -1, "DriverAvailability.count" => -1 }) do
      delete race_url(@race), params: { confirm_name: "britcar 24h " }
    end

    assert_redirected_to races_url
  end

  test "refuses to destroy race without its name typed" do
    [ nil, "", "Spa 24h" ].each do |typed|
      assert_no_difference "Race.count" do
        delete race_url(@race), params: { confirm_name: typed }
      end
      assert_redirected_to race_stints_url(@race)
      assert_equal "The name didn't match, so the race wasn't deleted.", flash[:alert]
    end
  end

  test "a refused settings autosave answers 422 with the reason" do
    patch race_url(@race), params: { race: { fuel_tank: "0" } }
    assert_response :unprocessable_entity
    assert_match "must be greater than 0", response.body
  end
end
