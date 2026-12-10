require "application_system_test_case"

# Two windows, each its own page and cable connection (see LiveUpdatesTest). Both share this browser's cookies,
# so both are "Alex"; each window marks only itself "(you)".
class PresenceTest < ApplicationSystemTestCase
  test "teammates' avatars come and go, and a teammate's change flashes the row naming them" do
    race = races(:one)
    visit race_stints_url(race)
    select "Alex", from: "Who are you?"
    click_on "Set"
    within("#presence") { assert_selector "[aria-label='Alex (you)']", count: 1 }
    teammate = current_window

    other = open_new_window
    within_window other do
      visit race_driver_availabilities_url(race)
      within("#presence") { assert_selector "[aria-label='Alex (you)']", count: 1; assert_selector "[aria-label='Alex']" }
    end

    within_window(teammate) do
      within("#presence") { assert_selector "[aria-label='Alex'][title='Alex: on Availability']" }
    end

    within_window other do
      visit race_stints_url(race)
      within("#stint_2") do
        select "fuel-save", from: "Fuel Mode"
        click_on "Save"
      end
      within("[role=status]#undo_toast") { assert_text "Stint 2" }
      within("#stint_2") { assert_no_text "changed this" }
    end

    within_window(teammate) do
      within("#stint_2") { assert_text "Alex changed this" }
      within("#phone_stint_2", visible: :all) { assert_text :all, "Alex changed this" } # the phone list, hidden here
      assert_no_text "changed this", wait: 8 # the flash runs out
    end

    within_window(teammate) do
      current_window.resize_to(390, 844) # the phone header shows the same avatars
      within("#presence") { assert_selector "[aria-label='Alex (you)']"; assert_selector "[aria-label='Alex']" }
    ensure
      current_window.resize_to(1400, 1400)
    end

    other.close
    within_window(teammate) { within("#presence") { assert_no_selector "[aria-label='Alex']" } }
  end
end
