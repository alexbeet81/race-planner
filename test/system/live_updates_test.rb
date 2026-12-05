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
end
