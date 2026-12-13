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

  test "editing a driver autosaves; a refused change is shown in place and keeps the typing" do
    visit race_drivers_url(@race)

    within "#driver_#{@driver.token}" do
      assert_no_button "Save"
      fill_in "Name", with: "Renamed\n"
      assert_text "Saved"
      select "(GMT+09:00) Asia/Tokyo", from: "Time zone"
      assert_text "Saved"
      fill_in "Max Stints in a row", with: "0\n"
      assert_text "Not saved"
      assert_field "Max Stints in a row", with: "0"
    end

    assert_equal [ "Renamed", "Asia/Tokyo" ], @driver.reload.values_at(:name, :time_zone)
  end

  test "a driver without a name is refused" do
    visit race_drivers_url(@race)
    page.execute_script "document.querySelector('#new_driver').noValidate = true"
    within("#new_driver") { click_on "Add driver" }

    assert_text "Name can't be blank"
  end

  test "removing a driver" do
    visit race_drivers_url(@race)
    accept_confirm { within("#driver_#{@driver.token}") { click_on "Remove" } }

    assert_text "Alex removed."
    assert_no_field "Name", with: "Alex"
  end

  test "entering, changing and clearing a Reference Lap" do
    visit race_drivers_url(@race)
    within("#driver_#{@driver.token}") { click_on "Lap times" }

    assert_no_button "Save lap times"
    fill_in "Morning standard", with: "1:58.8\n"
    within("#lap_time_grid") { assert_text "Saved" }
    assert_field "Morning standard", with: "1:58.8"

    fill_in "Morning standard", with: "1:57\n"
    assert_field "Morning standard", with: "1:57.0"

    fill_in "Morning standard", with: "118.8\n"
    within("#lap_time_grid") { assert_text "Not saved: Morning standard: Lap time must be typed as m:ss.sss" }
    assert_field "Morning standard", with: "118.8"
    within("#save_status") { assert_text "1 change not saved" }

    fill_in "Morning standard", with: ""
    find_field("Morning standard").send_keys(:enter)
    within("#save_status") { assert_text "All changes saved" }
    # Back to the estimate from Night's 1:59.5: 119.5 × 1.00 / 0.99
    assert_field "Morning standard", with: "", placeholder: "2:00.707"
  end

  test "a newly added Driver's grid marks Starting Guesses; typing a time replaces them" do
    visit race_drivers_url(@race)
    within "#new_driver" do
      fill_in "Name", with: "Jo"
      click_on "Add driver"
    end
    assert_text "Driver added."
    visit race_driver_url(@race, @race.drivers.find_by!(name: "Jo"))

    assert_field "Night standard", with: "", placeholder: "1:59.5"
    within("#lap_time_grid") { assert_text "guess", count: 2 }

    fill_in "Night standard", with: "1:58.0\n"
    within("#lap_time_grid") { assert_text "Saved" }
    within("#lap_time_grid") { assert_no_text "guess" }
    assert_field "Morning standard", with: "", placeholder: "1:59.192"
  end
end
