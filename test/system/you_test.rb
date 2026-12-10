require "application_system_test_case"

class YouTest < ApplicationSystemTestCase
  setup do
    @race = races(:one)
  end

  test "choosing your Driver is remembered in this browser and marks your Stints" do
    visit race_stints_url(@race)
    assert_no_text "(you)"

    select "Alex", from: "Who are you?"
    click_on "Set"
    within("#stint_1") { assert_text "Alex (you)" }
    visit race_stints_url(@race) # reload

    assert_select "Who are you?", selected: "Alex"
    within("#stint_1") { assert_text "Alex (you)"; assert_text(/Your Stint/i) }
    within("#stint_2") { assert_no_text(/Your Stint/i) }
    visit race_driver_availabilities_url(@race)
    assert_text(/Alex \(you\)/i)
    visit race_stints_url(@race)

    select "Just looking", from: "Who are you?"
    click_on "Set"
    assert_no_text "(you)"
    assert_select "Who are you?", selected: "Just looking"
  end
end
