require "application_system_test_case"

class RacesTest < ApplicationSystemTestCase
  setup do
    @race = races(:one)
  end

  test "creating a race with its settings" do
    visit races_url
    click_on "Create Race Plan →"

    fill_in "Race name", with: "Le Mans"
    fill_in "Session Start date", with: Date.new(2026, 9, 19)
    fill_in "Session Start time", with: "07:00"
    fill_in "Green Flag date", with: Date.new(2026, 9, 19)
    fill_in "Green Flag time", with: "08:00"
    fill_in "Duration hours", with: "24"
    fill_in "Time of Day at Green Flag", with: "08:00"
    fill_in "Tank size (L)", with: "108.9"
    fill_in "Fuel per lap, standard (L)", with: "3.71"
    fill_in "Pit stop time minutes", with: "1"
    fill_in "Pit stop time seconds", with: "14"
    click_on "Create race"

    assert_text "Race was successfully created"
    assert_selector "h1", text: "LE MANS"
    race = Race.find_by!(name: "Le Mans")
    assert_equal [ 24.hours.to_i, 74 ], [ race.race_duration.to_i, race.pit_stop_time.to_i ]
    assert_equal Time.utc(2026, 9, 19, 8), race.green_flag_at

    click_on "Settings"
    find("summary", text: "Advanced").click
    assert_field "Fuel-save laps are slower by (%)", with: "0.6"
    assert_selector "#time_of_day_periods div[id^=time_of_day_period_]", count: 4
  end

  test "impossible settings are refused" do
    visit edit_race_url(@race)
    assert_no_button "Save settings"
    fill_in "Tank size (L)", with: "0\n"

    within("#race_settings") { assert_text "Not saved: Tank size must be greater than 0" }
    assert_field "Tank size (L)", with: "0"
    assert_equal 108.9, @race.reload.fuel_tank.to_f
  end

  test "Time of Day at Green Flag can be changed once the race session starts" do
    visit race_stints_url(@race)
    click_on "Settings"
    fill_in "Time of Day at Green Flag", with: "09:30\n"

    within("#race_settings") { assert_text "Saved" }
    assert_equal "09:30", @race.reload.green_flag_time_of_day.strftime("%H:%M")
  end

  test "adding, editing and removing Time-of-Day Periods" do
    visit edit_race_url(@race)

    within "#new_time_of_day_period" do
      fill_in "Name", with: "Dusk"
      fill_in "Start", with: "19:00"
      fill_in "% slower", with: "-0.5"
      click_on "Add period"
    end
    assert_text "Period added."

    within "#time_of_day_period_#{time_of_day_periods(:morning).id}" do
      assert_text "→ 19:00"
      assert_no_button "Save"
      fill_in "% slower", with: "0.2\n"
      assert_text "Saved"
    end
    assert_equal 1.002, time_of_day_periods(:morning).reload.factor.to_f

    within "#time_of_day_period_#{time_of_day_periods(:morning).id}" do # Night holds Alex's Reference Lap
      click_on "Remove"
    end
    assert_text "Period removed."
    assert_equal %w[Dusk Night], @race.time_of_day_periods.pluck(:name)
  end

  test "deleting a race needs its name typed" do
    visit race_stints_url(@race)
    find("summary", text: "Delete").click
    fill_in "confirm_name", with: "Britcar 24h"
    click_on "Delete race"

    assert_current_path races_path
    assert_nil Race.find_by(id: @race.id)
  end

  test "a wrong name refuses the delete" do
    visit race_stints_url(@race)
    find("summary", text: "Delete").click
    fill_in "confirm_name", with: "Spa 24h"
    click_on "Delete race"

    assert_text "The name didn't match, so the race wasn't deleted."
    assert Race.exists?(@race.id)
  end

  test "copying a race for the next event opens the copy and remembers it" do
    visit race_stints_url(@race)
    find("summary", text: "Copy").click
    fill_in "New race name", with: "Britcar 24h 2027"
    fill_in "New start date", with: Date.new(2027, 3, 6)
    click_on "Copy race"

    assert_text "Race copied."
    assert_selector "h1", text: /Britcar 24h 2027/i
    copy = Race.find_by!(name: "Britcar 24h 2027")
    assert_current_path race_stints_path(copy)
    assert_equal Time.utc(2027, 3, 6, 8), copy.green_flag_at

    visit root_url
    assert_selector "#your-races li:first-child", text: /Britcar 24h 2027/i
  end
end
