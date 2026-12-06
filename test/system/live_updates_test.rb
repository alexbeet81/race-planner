require "application_system_test_case"

# Two windows, each its own page and cable connection: the devcontainer's selenium grid has one browser slot,
# so a second Capybara session would wait forever for it.
class LiveUpdatesTest < ApplicationSystemTestCase
  test "one teammate's edit appears on another teammate's open page" do
    race = races(:one)
    visit race_stints_url(race)
    within("#stint_1") { assert_text "Alex" }
    teammate = current_window

    within_window open_new_window do
      visit race_drivers_url(race)
      within("#driver_#{drivers(:one).id}") do
        fill_in "Name", with: "Alexandra"
        click_on "Save"
      end
      assert_text "Driver saved."
    end

    within_window(teammate) { within("#stint_1") { assert_text "Alexandra" } }
  end

  test "a teammate's save doesn't wipe what another teammate is still typing" do
    race = races(:one)
    visit edit_race_url(race)
    fill_in "Tank size (L)", with: "99.5"
    teammate = current_window

    within_window open_new_window do
      visit edit_race_url(race)
      fill_in "Duration hours", with: "12"
      click_on "Save settings"
      assert_text "Settings saved."
    end

    within_window(teammate) do
      assert_field "Duration hours", with: "12"     # the other save arrived
      assert_field "Tank size (L)", with: "99.5"    # and the unsaved typing survived it
      click_on "Save settings"
      assert_text "Settings saved."
    end

    race.reload
    assert_equal [ 12.hours.to_i, BigDecimal("99.5") ], [ race.race_duration.to_i, race.fuel_tank ]
  end
end
