require "application_system_test_case"

class DriversTest < ApplicationSystemTestCase
  setup do
    @driver = drivers(:one)
    @race = @driver.race
  end

  test "adding a driver" do
    visit race_drivers_url(@race)
    click_on "+ Add Driver"

    fill_in "Name", with: "New Driver"
    click_on "Create Driver"

    assert_text "Driver was successfully created"
    assert_text "NEW DRIVER"
  end

  test "editing a driver" do
    visit edit_race_driver_url(@race, @driver)

    fill_in "Name", with: "Renamed Driver"
    click_on "Update Driver"

    assert_text "Driver was successfully updated"
    assert_text "RENAMED DRIVER"
  end

  test "removing a driver" do
    visit race_driver_url(@race, @driver)
    accept_confirm { click_on "Destroy this driver" }

    assert_text "Driver was successfully removed"
  end
end
