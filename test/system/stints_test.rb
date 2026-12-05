require "application_system_test_case"

class StintsTest < ApplicationSystemTestCase
  setup do
    @stint = stints(:one)
    @race = @stint.race
  end

  test "adding a stint" do
    visit race_stints_url(@race)
    click_on "+ Add Stint"

    fill_in "Number", with: 2
    select @stint.driver.name, from: "Driver"
    click_on "Create Stint"

    assert_text "Stint was successfully created"
  end

  test "editing a stint" do
    visit edit_race_stint_url(@race, @stint)

    fill_in "Actual laps", with: 42
    click_on "Update Stint"

    assert_text "Stint was successfully updated"
  end
end
