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
end
