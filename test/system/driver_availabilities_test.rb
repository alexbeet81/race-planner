require "application_system_test_case"

class DriverAvailabilitiesTest < ApplicationSystemTestCase
  setup do
    @driver_availability = driver_availabilities(:one)
  end

  test "visiting the index" do
    visit driver_availabilities_url
    assert_selector "h1", text: "Driver availabilities"
  end

  test "should create driver availability" do
    visit driver_availabilities_url
    click_on "New driver availability"

    fill_in "Driver", with: @driver_availability.driver_id
    fill_in "Race", with: @driver_availability.race_id
    fill_in "Status", with: @driver_availability.status
    fill_in "Window end at", with: @driver_availability.window_end_at
    fill_in "Window start at", with: @driver_availability.window_start_at
    click_on "Create Driver availability"

    assert_text "Driver availability was successfully created"
    click_on "Back"
  end

  test "should update Driver availability" do
    visit driver_availability_url(@driver_availability)
    click_on "Edit this driver availability", match: :first

    fill_in "Driver", with: @driver_availability.driver_id
    fill_in "Race", with: @driver_availability.race_id
    fill_in "Status", with: @driver_availability.status
    fill_in "Window end at", with: @driver_availability.window_end_at.to_s
    fill_in "Window start at", with: @driver_availability.window_start_at.to_s
    click_on "Update Driver availability"

    assert_text "Driver availability was successfully updated"
    click_on "Back"
  end

  test "should destroy Driver availability" do
    visit driver_availability_url(@driver_availability)
    accept_confirm { click_on "Destroy this driver availability", match: :first }

    assert_text "Driver availability was successfully destroyed"
  end
end
