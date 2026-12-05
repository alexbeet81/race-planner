require "application_system_test_case"

class DriversTest < ApplicationSystemTestCase
  setup do
    @driver = drivers(:one)
    @race = @driver.race
  end

  test "adding a driver" do
    visit race_drivers_url(@race)

    within "#new_driver" do
      fill_in "Name", with: "Jo"
      select "(GMT+09:00) Asia/Tokyo", from: "Time zone"
      fill_in "Max Stints in a row", with: "2"
      click_on "Add driver"
    end

    assert_text "Driver added."
    assert_field "Name", with: "Jo"
  end

  test "editing a driver" do
    visit race_drivers_url(@race)

    within "#driver_#{@driver.id}" do
      fill_in "Name", with: "Renamed"
      click_on "Save"
    end

    assert_text "Driver saved."
    assert_field "Name", with: "Renamed"
  end

  test "a driver without a name is refused" do
    visit race_drivers_url(@race)
    page.execute_script "document.querySelector('#new_driver').noValidate = true"
    within("#new_driver") { click_on "Add driver" }

    assert_text "Name can't be blank"
  end

  test "removing a driver" do
    visit race_drivers_url(@race)
    accept_confirm { within("#driver_#{@driver.id}") { click_on "Remove" } }

    assert_text "Alex removed."
    assert_no_field "Name", with: "Alex"
  end

  test "entering, changing and clearing a Reference Lap" do
    visit race_drivers_url(@race)
    within("#driver_#{@driver.id}") { click_on "Lap times" }

    fill_in "Morning standard", with: "1:58.8"
    click_on "Save lap times"
    assert_text "Lap times saved."
    assert_field "Morning standard", with: "1:58.8"

    fill_in "Morning standard", with: "1:57"
    click_on "Save lap times"
    assert_field "Morning standard", with: "1:57.0"

    fill_in "Morning standard", with: ""
    click_on "Save lap times"
    assert_text "Lap times saved."
    # Back to the estimate from Night's 1:59.5: 119.5 × 1.00 / 0.99
    assert_field "Morning standard", with: "", placeholder: "2:00.707"
  end
end
