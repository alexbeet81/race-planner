require "application_system_test_case"

class StintsTest < ApplicationSystemTestCase
  setup do
    @stint = stints(:one)
  end

  test "visiting the index" do
    visit stints_url
    assert_selector "h1", text: "Stints"
  end

  test "should create stint" do
    visit stints_url
    click_on "New stint"

    fill_in "Actual in lap", with: @stint.actual_in_lap
    fill_in "Actual laps", with: @stint.actual_laps
    fill_in "Calculated laps", with: @stint.calculated_laps
    fill_in "Driver", with: @stint.driver_id
    fill_in "End at", with: @stint.end_at
    fill_in "Ideal in lap", with: @stint.ideal_in_lap
    fill_in "Ingame end at", with: @stint.ingame_end_at
    fill_in "Ingame start at", with: @stint.ingame_start_at
    fill_in "Number", with: @stint.number
    fill_in "Race", with: @stint.race_id
    fill_in "Start at", with: @stint.start_at
    click_on "Create Stint"

    assert_text "Stint was successfully created"
    click_on "Back"
  end

  test "should update Stint" do
    visit stint_url(@stint)
    click_on "Edit this stint", match: :first

    fill_in "Actual in lap", with: @stint.actual_in_lap
    fill_in "Actual laps", with: @stint.actual_laps
    fill_in "Calculated laps", with: @stint.calculated_laps
    fill_in "Driver", with: @stint.driver_id
    fill_in "End at", with: @stint.end_at.to_s
    fill_in "Ideal in lap", with: @stint.ideal_in_lap
    fill_in "Ingame end at", with: @stint.ingame_end_at.to_s
    fill_in "Ingame start at", with: @stint.ingame_start_at.to_s
    fill_in "Number", with: @stint.number
    fill_in "Race", with: @stint.race_id
    fill_in "Start at", with: @stint.start_at.to_s
    click_on "Update Stint"

    assert_text "Stint was successfully updated"
    click_on "Back"
  end

  test "should destroy Stint" do
    visit stint_url(@stint)
    accept_confirm { click_on "Destroy this stint", match: :first }

    assert_text "Stint was successfully destroyed"
  end
end
