require "application_system_test_case"

class RacesTest < ApplicationSystemTestCase
  setup do
    @race = races(:one)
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

    within "#time_of_day_period_#{time_of_day_periods(:morning).token}" do
      assert_text "→ 19:00"
      assert_no_button "Save"
      fill_in "% slower", with: "0.2\n"
      assert_text "Saved"
    end
    assert_equal 1.002, time_of_day_periods(:morning).reload.factor.to_f

    within "#time_of_day_period_#{time_of_day_periods(:morning).token}" do # Night holds Alex's Reference Lap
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
