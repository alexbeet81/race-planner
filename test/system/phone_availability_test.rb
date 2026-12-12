require "application_system_test_case"

# Availability at a phone's width: Team Availability, whose to edit, tap to paint and Fill a range.
# Race one: Green Flag 08:00 UTC, 24h; Alex (Europe/London, BST) on Stint 1 from 08:00; Night from 21:00 Time of Day.
class PhoneAvailabilityTest < ApplicationSystemTestCase
  setup do
    @race = races(:one)
    @alex = drivers(:one)
    @jo = @race.drivers.create!(name: "Jo")
    page.current_window.resize_to(390, 844) # one window: the grid has a single browser slot
  end

  teardown { page.current_window.resize_to(1400, 1400) }

  def pick_you(name)
    visit race_driver_availabilities_url(@race)
    select name, from: "Who are you?"
    click_on "Set"
    assert_text "#{name} (you)" # the page has loaded, so a lock taken next isn't rendered into it
  end

  test "Team Availability shows every Driver's lane with their Stints, and whose Availability to edit" do
    pick_you "Alex"

    assert_no_selector "#slot_#{@alex.id}_#{Time.utc(2026, 9, 19, 8).to_i}" # desktop grid hidden
    within "#team_availability" do
      assert_text "Team Availability"
      assert_text "Your Local Time (BST)"
      assert_selector "[aria-label='Alex (you): 24 h not set, 1 Stint']"
      assert_selector "[aria-label='Jo: 24 h not set, 0 Stints']"
    end

    assert_selector "a[aria-current=true]", text: /\AAlex \(you\)\s+24 h not set\z/
    assert_no_text "will see you changed it"
    assert_selector :button, "09:00 BST: Not set, Stint 1"
    assert_selector :button, "22:00 BST: Not set, Night" # 21:00 UTC is 21:00 Time of Day

    click_link "Jo"
    assert_text "Editing Jo's Availability. Jo will see you changed it."
  end

  test "tapping a slot paints it; Fill a range paints every half-hour between two taps" do
    pick_you "Alex"

    choose "Tentative"
    find(:button, "09:00 BST: Not set, Stint 1").click
    assert_selector :button, "09:00 BST: Tentative, Stint 1"
    assert @race.driver_availabilities.find_by(driver: @alex, window_start_at: Time.utc(2026, 9, 19, 8)).tentative?

    choose "Open"
    check "Fill a range"
    find(:button, "11:00 BST: Not set").click
    assert_text "Now tap the last half-hour"
    find(:button, "09:30 BST: Not set, Stint 1").click

    assert_selector :button, "10:30 BST: Open"
    assert_selector "a", text: /Alex \(you\)\s+21.5 h not set/
    assert_equal %w[tentative open open open open],
                 @race.driver_availabilities.where(driver: @alex).order(:window_start_at).last(5).map(&:status)

    choose "Clear"
    uncheck "Fill a range"
    find(:button, "11:00 BST: Open").click
    assert_selector :button, "11:00 BST: Not set"
  end

  test "a tap and a Fill a range colour the half-hours before the save lands, each sending one save, without a reload" do
    pick_you "Alex"
    page.execute_script("window.notReloaded = true")
    hold_saves

    choose "Blocked"
    find(:button, "09:00 BST: Not set, Stint 1").click
    assert_selector :button, "09:00 BST: Blocked, Stint 1"
    assert_equal 1, page.evaluate_script("window.saves.length")
    assert_equal 0, @race.driver_availabilities.blocked.count # not saved yet
    page.execute_script("window.saves[0]()")
    within("#save_status") { assert_text "Saved" }

    choose "Open"
    check "Fill a range"
    find(:button, "11:00 BST: Not set").click
    assert_equal 1, page.evaluate_script("window.saves.length")
    find(:button, "09:30 BST: Not set, Stint 1").click
    assert_selector :button, "10:00 BST: Open"
    assert_selector :button, "10:30 BST: Open"
    assert_selector :button, "11:00 BST: Open"
    assert_equal 2, page.evaluate_script("window.saves.length")
    page.execute_script("window.saves[1]()")

    within("#team_availability") { assert_selector "[aria-label='Alex (you): 21.5 h not set, 1 Stint']" } # Team Availability caught up
    assert_equal %w[blocked open open open open],
                 @race.driver_availabilities.where(driver: @alex).order(:window_start_at).last(5).map(&:status)
    assert page.evaluate_script("window.notReloaded")
  end

  test "a status picked while the page catches up after a save is kept" do
    pick_you "Alex"
    hold_page_loads
    choose "Tentative"
    find(:button, "09:00 BST: Not set, Stint 1").click
    within("#save_status") { assert_text "Saved" }

    choose "Open"
    check "Fill a range"
    page.execute_script("window.loads.forEach((load) => load())") # the page loaded for the URL as it was at the tap
    within("#team_availability") { assert_selector "[aria-label='Alex (you): 23.5 h not set, 1 Stint']" }

    assert_checked_field "Open"
    assert_checked_field "Fill a range"
    assert_current_path(/status=open/)
  end

  test "a failed save puts the half-hour back and says so" do
    pick_you "Alex"
    page.execute_script("window.fetch = () => Promise.reject(new TypeError('offline'))")

    assert_no_difference("DriverAvailability.count") do
      find(:button, "09:00 BST: Not set, Stint 1").click
      within("#save_status") { assert_text "Your change wasn't saved" }
    end
    assert_selector :button, "09:00 BST: Not set, Stint 1"
  end

  test "a tap while another tab edits is undone and says Someone else is editing" do
    pick_you "Alex"
    EditLock.insert({ race_id: @race.id, holder: "another tab", active_at: Time.current }) # no live refresh, like EditLock.take

    assert_no_difference("DriverAvailability.count") do
      find(:button, "09:00 BST: Not set, Stint 1").click
      within("#save_status") { assert_text "Someone else is editing" }
    end
    assert_selector :button, "09:00 BST: Not set, Stint 1"
    EditLock.delete_all

    find(:button, "09:00 BST: Not set, Stint 1").click
    within("#save_status") { assert_text "Saved" }
    assert_equal 1, DriverAvailability.where(driver: @alex, window_start_at: "2026-09-19 08:00").count
  end

  test "while another tab holds the lock, the phone shows Someone else is editing and refuses taps" do
    pick_you "Alex"
    assert_no_text "Someone else is editing"
    EditLock.take(@race, "another tab") # broadcast, as a desktop tab's press would

    assert_text "Someone else is editing"
    page.execute_script("window.sent = 0; const fetch = window.fetch; window.fetch = (...args) => (window.sent++, fetch(...args))")
    find(:button, "10:00 BST: Not set").click
    assert_selector :button, "10:00 BST: Not set"
    sleep 0.5
    assert_equal 0, page.evaluate_script("window.sent") # refused before it starts: no lock take, no save

    EditLock.release(@race, "another tab")
    assert_no_text "Someone else is editing"
    find(:button, "10:00 BST: Not set").click
    within("#save_status") { assert_text "Saved" }
  end

  private

  # Holds each Availability save until the test calls window.saves[n]().
  def hold_saves
    page.execute_script(<<~JS)
      window.saves = []
      const fetch = window.fetch
      window.fetch = (...args) => String(args[0]).includes("paint")
        ? new Promise((resolve) => window.saves.push(() => resolve(fetch(...args))))
        : fetch(...args)
    JS
  end

  # Holds each page load (a GET of the Availability page) until the test calls window.loads[n]().
  def hold_page_loads
    page.execute_script(<<~JS)
      window.loads = []
      const fetch = window.fetch
      window.fetch = (...args) => (args[1]?.method || "GET") === "GET" && /availability(\\?|$)/.test(String(args[0]))
        ? new Promise((resolve) => window.loads.push(() => resolve(fetch(...args))))
        : fetch(...args)
    JS
  end
end
