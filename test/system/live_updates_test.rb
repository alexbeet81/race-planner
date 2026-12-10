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

  test "saving one form keeps what's typed but unsaved in another form on the same page" do
    visit race_stints_url(races(:one))
    within("#stint_2") { fill_in "Pace Adjustment (s/lap)", with: "0.75" }
    within("#stint_1") do
      fill_in "Actual Laps", with: "27"
      click_on "Save"
    end

    assert_text "Stint 1: Actual Laps → 27"
    within("#stint_1") { assert_field "Actual Laps", with: "27" }
    within("#stint_2") { assert_field "Pace Adjustment (s/lap)", with: "0.75" }
  end
end

class UndoToastTest < ApplicationSystemTestCase
  test "your own change gets an Undo toast that restores it for everyone; a teammate's doesn't" do
    race = races(:one)
    race.drivers.create!(name: "Jo").reference_laps.create!(time_of_day_period: time_of_day_periods(:morning), fuel_mode: "standard", lap_time: "1:50.0")
    visit race_stints_url(race)
    teammate = current_window

    mine = open_new_window
    within_window mine do
      visit race_stints_url(race)
      within("#stint_1") do
        select "Jo", from: "Driver"
        click_on "Save"
      end
      within("[role=status]#undo_toast") { assert_text "Stint 1: Driver → Jo" }
    end

    within_window(teammate) do
      within("#stint_1") { assert_text "Jo" }
      assert_no_selector "#undo_toast"
    end

    within_window mine do
      within("#undo_toast") { click_on "Undo" }
      within("[role=status]#undo_toast") { assert_text "Stint 1: Driver → Alex" }
      assert_no_selector "#undo_toast", wait: 10 # fades by itself
    end

    within_window(teammate) do
      within("#stint_1") { assert_text "Alex" }
      assert_no_selector "#undo_toast"
    end
    assert_equal "Alex", race.stints.find_by!(number: 1).driver.name
  end
end
