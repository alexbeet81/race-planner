require "test_helper"

class RacesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @race = races(:one)
  end

  test "should get index" do
    get races_url
    assert_response :success
  end

  test "the wizard starts on Event" do
    get new_race_url
    assert_response :success
    assert_select "button[name='pick[preset]'][value=custom]", text: /Custom race/
  end

  test "picking a Preset moves on to its Time slots, keeping earlier answers" do
    get new_race_url, params: { wizard: { drivers: { "0" => { name: "Alex" } } }, pick: { preset: "le-mans-24" } }
    assert_select "button[name='pick[slot]']", Preset.find("le-mans-24").slots.size
    assert_select "input[type=hidden][name='wizard[drivers][0][name]'][value=Alex]"
  end

  test "Drivers can be added and removed" do
    get new_race_url, params: { step: "drivers", add_driver: "1", wizard: { drivers: { "0" => { name: "Alex" } } } }
    assert_select "input[name^='wizard[drivers]'][name$='[name]']", 2

    get new_race_url, params: { step: "drivers", remove_driver: "0", wizard: { drivers: { "0" => { name: "Alex" }, "1" => { name: "Ted" } } } }
    assert_select "input[name^='wizard[drivers]'][name$='[name]']", 1
    assert_select "input[value=Ted]"
  end

  test "Review shows the Schedule without saving it" do
    assert_no_difference("Race.count") do
      get new_race_url, params: { step: "review", wizard: wizard_answers }
    end
    assert_select "#review_stints tr", minimum: 2
  end

  test "Review says why a Schedule can't be made" do
    get new_race_url, params: { step: "review", wizard: wizard_answers(drivers: {}) }
    assert_select "#review", text: /Add at least one Driver/
  end

  test "Create Race saves it, remembers it and shows its Share Link" do
    assert_difference("Race.count") do
      post races_url, params: { wizard: wizard_answers }
    end

    race = Race.last
    assert_redirected_to share_race_url(race)
    follow_redirect!
    assert_select "input[value='#{race_stints_url(race)}']"
  end

  test "Create Race with bad answers shows why and saves nothing" do
    assert_no_difference("Race.count") do
      post races_url, params: { wizard: wizard_answers(drivers: { "0" => { name: "Alex", typical_lap: "fast" } }) }
    end
    assert_response :unprocessable_entity
    assert_select "#review", text: /Alex: Lap time/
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
