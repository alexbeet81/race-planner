require "application_system_test_case"

# Only the changed parts of the Availability page are updated, and nothing loads the page.
# Race one: Green Flag 08:00 UTC, 24h; Alex on Stint 1. Ann can drive too.
class AvailabilityPartsTest < ApplicationSystemTestCase
  setup do
    @race = races(:one)
    @alex = drivers(:one)
    @ann = @race.drivers.create!(name: "Ann", colour: "#22c55e", time_zone: "Europe/London")
    @ann.reference_laps.create!(time_of_day_period: time_of_day_periods(:morning), fuel_mode: "standard", lap_time: "1:50.0")
  end

  teardown { page.current_window.resize_to(1400, 1400) }

  test "Set Availability updates its lane, the hours, warnings, verdicts and the phone layout, and leaves other lanes' elements alone" do
    set_availability @alex, "open", @race.green_flag_at, @race.chequered_flag_at - 30.minutes
    visit race_driver_availabilities_url(@race, tool: "blocked")
    page.execute_script("window.anns = [...document.querySelector('[data-lane=Ann]').querySelectorAll('*')]")

    assert_no_page_load do
      find(:button, "Alex 08:00 UTC (09:00 BST): Open").click
      within("#save_status") { assert_text "Saved" }
      find("[role=switch]").click
      assert_selector "[data-lane='Alex'] [data-warning]", text: "1" # blocked over their own Stint
      drag_over(2, "Alex") { assert_text "Open" }
      find(:button, "Done").click
      find(:button, "Ann 08:00 UTC (09:00 BST): Not filled in").click
      within("[data-lane='Ann']") { assert_text "23.5 h to fill" }
      assert_text "Ann: 23.5 h"
      find("[role=switch]").click
      drag_over(1, "Ann") { assert_text "Blocked" }
    end
    assert page.evaluate_script("window.anns.every((element) => element.isConnected)")

    page.current_window.resize_to(390, 844)
    assert_selector "[aria-label='Alex: All set, 1 Stint']"
    assert_selector :button, "08:00 UTC: Blocked, Stint 1"
  end

  test "Stint edits, Unassign all and Undo each update the lanes, counts, header and panel" do
    visit race_driver_availabilities_url(@race, edit: "stints")
    laps = find("#expected_total_laps").text

    assert_no_page_load do
      find("[data-lane='Unassigned']").find(:button, "2", exact_text: true).drag_to find("[data-lane='Ann']")
      within("[data-lane='Ann']") { assert_text "1 Stint" }
      within("#stint_panel") { assert_text "Stint 2"; assert_text "Ann isn't open for all of this Stint" }
      assert_selector "[data-lane='Ann'] [data-selected]", text: "2"
      assert_no_selector "#expected_total_laps", text: /\A#{laps}\z/ # Ann is faster

      within("#undo_toast") { click_on "Undo" }
      within("[data-lane='Ann']") { assert_text "0 Stints" }
      within("[data-lane='Unassigned']") { assert_selector "[data-selected]", text: "2" }
      assert_selector "#expected_total_laps", text: /\A#{laps}\z/
      within("[role=status]#undo_toast") { assert_text "Stint 2: Driver → Unassigned" }

      within("#stint_panel") do
        find("label", text: "Fuel-save").click
        assert_text "Saved"
        check "New tyres at the start of this Stint"
      end
      within("#undo_toast") { assert_text "Change tyres → yes" }

      click_on "Unassign all Stints"
      within("dialog[open]") { click_on "Unassign all" }
      assert_button "Unassign all Stints", disabled: true
      within("#undo_toast") { click_on "Undo" }
      assert_text "Drivers put back."
      within("[data-lane='Alex']") { assert_text "1 Stint" }
      assert_no_selector "#undo_toast"
    end
  end

  test "a teammate's changes arrive without loading the page and keep what you were doing" do
    visit race_driver_availabilities_url(@race)
    assert_live
    select "Alex", from: "Who are you?"
    click_on "Set"
    click_on "My Local Time"
    click_on "Blocked"
    find("[role=switch]").click
    click_on "1", exact: true
    within("#stint_panel") { assert_text "Stint 1" }
    page.current_window.resize_to(800, 500)
    find("summary", text: "Copy").click
    fill_in "New race name", with: "Half-ty"
    page.execute_script("document.querySelector('.overflow-x-auto').scrollLeft = 60; window.scrollTo(0, 150)")
    scroll = -> { page.evaluate_script("[ document.querySelector('.overflow-x-auto').scrollLeft, window.scrollY ]") }
    before = scroll.call
    assert_operator before.min, :>, 0

    assert_no_page_load do
      @race.stints.create!(number: 2, driver: @ann)
      within("[data-lane='Ann']") { assert_text "1 Stint" }
      set_availability @alex, "tentative", @race.green_flag_at, @race.green_flag_at + 90.minutes
      within("#stint_panel") { assert_button "Alex Tentative" }

      assert_equal before, scroll.call
      assert_equal "Half-ty", page.evaluate_script("document.activeElement.value")
      assert_selector "[role=switch][aria-checked=true]"
      assert_selector "[data-lane='Alex'] [data-selected]", text: "1"
      assert_selector "[data-clock=local][data-tool=blocked]"
      assert_selector "#presence [role=img]", count: 1

      @ann.update!(name: "Annabel", colour: "#3b82f6")
      assert_selector "[data-lane='Annabel']"
      @race.update!(name: "Renamed", green_flag_at: @race.green_flag_at + 1.hour)
      assert_selector "h1", text: "Renamed"
      assert_title(/Renamed/)
      within("#time_rows") { assert_selector "[data-real-time]", text: "10:00", match: :first }
      @race.drivers.create!(name: "Bea")
      assert_selector "[data-lane='Bea']"
      assert_equal "Half-ty", page.evaluate_script("document.activeElement.value")
      assert_selector "[role=switch][aria-checked=true]"
      assert_selector "[data-lane='Alex'] [data-selected]", text: "1"
      assert_no_selector "button[name=to]:enabled"
      Driver.find(@ann.id).destroy!
      assert_no_selector "[data-lane='Annabel']"
    end
  end

  test "teammates' changes during your drag wait until you let go, and lead to one fetch" do
    visit race_driver_availabilities_url(@race, tool: "open")
    assert_live
    page.execute_script(<<~JS)
      window.fetches = 0
      const fetch = window.fetch
      window.fetch = (...args) => { if (String(args[0]).includes("parts=1")) window.fetches++; return fetch(...args) }
    JS
    assert_no_page_load do
      mouse = page.driver.browser.action
      mouse.move_to(find(:button, "Alex 08:00 UTC (09:00 BST): Not filled in").native).click_and_hold.perform
      set_availability @ann, "blocked", @race.green_flag_at, @race.green_flag_at
      set_availability @ann, "blocked", @race.green_flag_at + 30.minutes, @race.green_flag_at + 30.minutes
      sleep 1
      assert_selector :button, "Ann 08:00 UTC (09:00 BST): Not filled in"

      mouse.release.perform
      assert_selector :button, "Ann 08:30 UTC (09:30 BST): Blocked"
      assert_selector :button, "Alex 08:00 UTC (09:00 BST): Open"
      assert_operator page.evaluate_script("window.fetches"), :<=, 1 # none if the save's answer already holds them
    end
  end

  test "an answer from before your edit isn't drawn over it" do
    visit race_driver_availabilities_url(@race, tool: "open")
    assert_live
    hold_answers "GET", "parts=1"
    set_availability @ann, "blocked", @race.green_flag_at, @race.green_flag_at
    assert_answers_held 1

    find(:button, "Alex 08:00 UTC (09:00 BST): Not filled in").click
    within("#save_status") { assert_text "Saved" }
    release_answers
    assert_answers_held 2 # asked again
    assert_selector :button, "Alex 08:00 UTC (09:00 BST): Open"
    release_answers
    assert_selector :button, "Ann 08:00 UTC (09:00 BST): Blocked"
    assert_selector :button, "Alex 08:00 UTC (09:00 BST): Open"
  end

  test "quick taps on a phone all stay, whichever answer comes first" do
    page.current_window.resize_to(390, 844)
    visit race_driver_availabilities_url(@race)
    hold_answers "POST", "/availability"
    assert_no_page_load do
      find(:button, "08:00 UTC: Not set, Stint 1").click
      assert_answers_held 1
      find(:button, "10:00 UTC: Not set").click
      assert_answers_held 2
      page.execute_script("window.answers[0]()")
      sleep 0.3
      assert_selector :button, "10:00 UTC: Open"
      page.execute_script("window.answers[1]()")
      assert_selector "[aria-label='Alex: 23 h not set, 1 Stint']"
      assert_selector :button, "08:00 UTC: Open, Stint 1"
    end
  end

  test "a later tap's answer isn't drawn while an earlier tap is still saving" do
    page.current_window.resize_to(390, 844)
    visit race_driver_availabilities_url(@race)
    hold_answers "POST", "/availability"
    page.execute_script(<<~JS) # the first save reaches the server only when the test sends it
      const fetch = window.fetch
      window.fetch = (...args) => {
        if (args[1]?.method !== "POST" || !String(args[0]).endsWith("/availability") || window.sendFirst) return fetch(...args)
        return new Promise((resolve) => window.sendFirst = () => resolve(fetch(...args)))
      }
    JS
    find(:button, "08:00 UTC: Not set, Stint 1").click
    Timeout.timeout(5) { sleep 0.05 until page.evaluate_script("Boolean(window.sendFirst)") }
    find(:button, "10:00 UTC: Not set").click
    assert_answers_held 1
    release_answers
    sleep 0.3
    assert_selector :button, "08:00 UTC: Open, Stint 1", wait: 0

    page.execute_script("window.sendFirst()")
    assert_answers_held 2
    release_answers
    assert_selector "[aria-label='Alex: 23 h not set, 1 Stint']"
    assert_selector :button, "08:00 UTC: Open, Stint 1"
    assert_selector :button, "10:00 UTC: Open"
  end

  test "a Race locked or deleted elsewhere loads the page, which says so" do
    visit race_driver_availabilities_url(@race)
    assert_live
    @race.change_password("abcd2345")
    assert_field "Race password" # locked out: the page is loaded, which shows the prompt
    fill_in "Race password", with: "abcd-2345"
    click_on "Unlock"
    assert_no_field "Race password"
    visit race_driver_availabilities_url(@race)
    assert_live
    @ann.reload.update!(name: "Zoe")
    assert_selector "[data-lane='Zoe']"
    @race.destroy!
    assert_no_selector "[data-lane]"
  end

  private

  # As a teammate would: saved, and one refresh signal sent.
  def set_availability(driver, status, from, to)
    slots = DriverAvailability.slots(from, to + DriverAvailability::SLOT)
    DriverAvailability.where(driver:, window_start_at: slots).delete_all
    DriverAvailability.insert_all!(slots.map { { driver_id: driver.id, race_id: @race.id, status:, window_start_at: it, window_end_at: it + DriverAvailability::SLOT } })
    @race.refresh_open_pages
  end

  # Drags a Stint over a Driver's lane, checks what the lane says, and drops it back where it was.
  def drag_over(number, lane, &)
    stint = find("[data-stint='#{number}']")
    page.driver.browser.action.move_to(stint.native).click_and_hold.move_to(find("[data-lane='#{lane}'] [data-driver-tag]").native).perform
    within("[data-lane='#{lane}'] [data-verdict]", &)
  ensure
    page.driver.browser.action.move_to(find("[data-lane]:has([data-stint='#{number}']) [data-driver-tag]").native).release.perform
  end
end
