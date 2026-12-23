require "application_system_test_case"

# Race one: Green Flag 08:00 UTC, 24h. Alex is in Europe/London (BST in September).
class DriverAvailabilitiesTest < ApplicationSystemTestCase
  setup do
    @race = races(:one)
    @driver = drivers(:one)
  end

  test "a fresh visit opens Set Availability with Open chosen and no Stints" do
    @race.drivers.create!(name: "Ann", colour: "#22c55e")
    visit race_driver_availabilities_url(@race)

    assert_selector "h2", text: "SET AVAILABILITY"
    assert_text "Tell the team when each Driver can drive."
    assert_selector "[role=switch][aria-checked=false]", text: "Edit Stints"
    assert_selector "button[aria-pressed=true]", text: "Open"
    assert_text "Each cell is 30 minutes. Setting Open."
    assert_equal [ "Alex", "Ann" ], lane_names
    assert_no_selector "[data-stint]"
    assert_no_text "Click a Stint to edit it."
    assert_no_button "Unassign all Stints"
  end

  test "the text is for you once you say who you are, and your lane comes first" do
    @race.drivers.create!(name: "Ann", colour: "#22c55e")
    visit race_driver_availabilities_url(@race)
    assert_text "Click or drag along a Driver's lane"
    assert_button "Open Can drive"
    assert_button "Blocked Can't drive"
    assert_no_button "My Local Time"
    assert_text "Alex: 24 h · Ann: 24 h"

    pick_you "Ann"
    assert_selector "h2", text: "SET YOUR AVAILABILITY"
    assert_text "Tell the team when you can drive."
    assert_text "Click or drag along your lane"
    assert_button "Open I can drive"
    assert_button "Blocked I can't drive"
    assert_button "My Local Time"
    assert_text "Ann (you): 24 h · Alex: 24 h"
    assert_equal [ "Ann", "Alex" ], lane_names
  end

  test "Edit Stints shows Stints, the Unassigned lane and the panel without loading the page; Done goes back" do
    unassigned = Schedule.for(@race).stints.count { !it.driver }
    visit race_driver_availabilities_url(@race)
    page.execute_script("window.notReloaded = true")

    find("[role=switch]").click
    assert_selector "[role=switch][aria-checked=true]"
    assert_selector "h2", text: "EDIT STINTS"
    assert_equal [ "Alex", "Unassigned" ], lane_names
    within("[data-lane='Alex']") { assert_text "1 Stint"; assert_selector :button, "1", exact_text: true }
    within("[data-lane='Unassigned']") { assert_text "#{unassigned} need a Driver"; assert_selector :button, "2", exact_text: true }
    assert_text "Click a Stint to edit it."
    assert_no_text "h to fill"

    click_on "Done"
    assert_selector "[role=switch][aria-checked=false]"
    assert_no_selector "[data-stint]"
    assert_equal [ "Alex" ], lane_names
    assert page.evaluate_script("window.notReloaded")
  end

  test "a reload keeps the mode, status and clock; a fresh visit doesn't" do
    visit race_driver_availabilities_url(@race)
    pick_you "Alex"
    click_on "Blocked"
    assert_text "Setting Blocked."
    click_on "My Local Time"
    within("#time_rows") { assert_selector "[data-real-time]", text: "09:00", match: :first }
    find("[role=switch]").send_keys(:space) # by keyboard
    assert_selector "[role=switch][aria-checked=true]"

    refresh
    assert_selector "[role=switch][aria-checked=true]"
    within("#time_rows") { assert_selector "[data-real-time]", text: "09:00", match: :first }
    click_on "Done"
    assert_text "Setting Blocked."

    within("nav[aria-label='Race pages']") { click_on "Availability" }
    assert_text "Setting Open."
    within("#time_rows") { assert_selector "[data-real-time]", text: "08:00", match: :first }
  end

  test "the clock switch changes the time labels (every 2 hours) without loading the page" do
    visit race_driver_availabilities_url(@race)
    pick_you "Alex"

    page.execute_script("window.notReloaded = true")
    within("#time_rows") do
      assert_text "Time of Day"
      assert_equal %w[08:00 10:00 12:00], all("[data-real-time]").first(3).map(&:text)
    end
    click_on "My Local Time"
    within("#time_rows") { assert_selector "[data-real-time]", text: "09:00", match: :first }
    click_on "Real Time (UTC)"
    within("#time_rows") { assert_selector "[data-real-time]", text: "08:00", match: :first }
    assert page.evaluate_script("window.notReloaded")
  end

  test "going back to just looking puts the clock back to Real Time" do
    visit race_driver_availabilities_url(@race)
    pick_you "Alex"
    click_on "My Local Time"
    assert_current_path(/clock=local/)

    select "Just looking", from: "Who are you?"
    click_on "Set"
    assert_no_button "My Local Time"
    within("#time_rows") { assert_text "Real Time (UTC)"; assert_selector "[data-real-time]", text: "08:00", match: :first }
    assert_no_current_path(/clock=local/)
  end

  test "hours left to fill follow your own save, per Driver and for the whole Race" do
    slots = DriverAvailability.slots(@race.green_flag_at, @race.chequered_flag_at)
    slots.drop(2).each { @race.driver_availabilities.create!(driver: @driver, status: "open", window_start_at: it, window_end_at: it + DriverAvailability::SLOT) }
    visit race_driver_availabilities_url(@race)
    within("[data-lane='Alex']") { assert_text "1 h to fill" }
    assert_text "Alex: 1 h"

    find(:button, "Alex 08:00 UTC (09:00 BST): Not filled in").click
    within("[data-lane='Alex']") { assert_text "0.5 h to fill" }
    assert_text "Alex: 0.5 h"
    within("#save_status") { assert_text "Saved" }

    find(:button, "Alex 08:30 UTC (09:30 BST): Not filled in").click
    within("[data-lane='Alex']") { assert_text "All filled in" }
    assert_text "Everyone has filled in the whole Race"

    refresh # the server says the same
    within("[data-lane='Alex']") { assert_text "All filled in" }
    assert_text "Everyone has filled in the whole Race"
  end

  test "in Edit Stints a half-hour can't be changed by mouse or keyboard" do
    visit race_driver_availabilities_url(@race, edit: "stints")
    slot = find(:button, "Alex 20:00 UTC (21:00 BST): Not filled in", disabled: true)

    assert_no_difference("DriverAvailability.count") do
      page.driver.browser.action.move_to(slot.native).click.perform
      page.execute_script("arguments[0].focus()", slot)
      assert_not page.evaluate_script("document.activeElement === arguments[0]", slot)
      sleep 0.5 # no save goes out
    end
    assert_selector :button, "Alex 20:00 UTC (21:00 BST): Not filled in", disabled: true
  end

  test "Edit Stints judges Stints by the Availability just set" do
    visit race_driver_availabilities_url(@race)
    find(:button, "Alex 08:00 UTC (09:00 BST): Not filled in").drag_to find(:button, "Alex 09:30 UTC (10:30 BST): Not filled in")
    within("#save_status") { assert_text "Saved" }

    find("[role=switch]").click
    assert_no_selector "[data-lane='Alex'] [data-warning]"
  end

  test "Driver names are tags outlined in their colour" do
    visit race_driver_availabilities_url(@race)
    within("[data-lane='Alex']") { assert_selector "[data-driver-tag][style*='border-color: #{drivers(:one).colour}']", text: "ALEX" }
  end

  test "clicking a half-hour sets it to the chosen status, and Clear removes it" do
    visit race_driver_availabilities_url(@race)

    click_on "Tentative"
    assert_current_path(/tool=tentative/)
    find(:button, "Alex 08:00 UTC (09:00 BST): Not filled in").click
    assert_selector :button, "Alex 08:00 UTC (09:00 BST): Tentative"

    click_on "Clear"
    assert_current_path(/tool=clear/) # picked before setting
    find(:button, "Alex 08:00 UTC (09:00 BST): Tentative").click
    assert_selector :button, "Alex 08:00 UTC (09:00 BST): Not filled in"
  end

  test "dragging along a lane sets the whole range" do
    visit race_driver_availabilities_url(@race, tool: "open")

    find(:button, "Alex 08:00 UTC (09:00 BST): Not filled in").drag_to find(:button, "Alex 09:00 UTC (10:00 BST): Not filled in")
    assert_selector :button, "Alex 09:00 UTC (10:00 BST): Open"
    assert_selector :button, "Alex 08:30 UTC (09:30 BST): Open"
    assert_selector :button, "Alex 08:00 UTC (09:00 BST): Open"
    assert_selector :button, "Alex 09:30 UTC (10:30 BST): Not filled in"
  end

  test "a drag colours the half-hours before the save lands, either way round, and sends one save" do
    visit race_driver_availabilities_url(@race, tool: "blocked")
    page.execute_script("window.notReloaded = true")
    hold_saves

    find(:button, "Alex 09:00 UTC (10:00 BST): Not filled in").drag_to find(:button, "Alex 08:00 UTC (09:00 BST): Not filled in")
    assert_selector :button, "Alex 08:00 UTC (09:00 BST): Blocked"
    assert_selector :button, "Alex 08:30 UTC (09:30 BST): Blocked"
    assert_selector :button, "Alex 09:00 UTC (10:00 BST): Blocked"
    assert_equal 1, page.evaluate_script("window.saves.length")
    assert_equal 0, @race.driver_availabilities.blocked.count # not saved yet

    page.execute_script("window.saves[0]()")
    within("#save_status") { assert_text "Saved" }
    assert_equal 3, @race.driver_availabilities.blocked.count
    assert page.evaluate_script("window.notReloaded")
  end

  test "a failed save puts the half-hours back and says so" do
    visit race_driver_availabilities_url(@race, tool: "open")
    page.execute_script("window.fetch = () => Promise.reject(new TypeError('offline'))")

    assert_no_difference("DriverAvailability.count") do
      find(:button, "Alex 08:00 UTC (09:00 BST): Not filled in").click
      within("#save_status") { assert_text "Your change wasn't saved" }
    end
    assert_selector :button, "Alex 08:00 UTC (09:00 BST): Not filled in"
  end

  test "a teammate's change during your drag appears only after your save" do
    visit race_driver_availabilities_url(@race, tool: "open")
    mouse = page.driver.browser.action
    mouse.move_to(find(:button, "Alex 08:00 UTC (09:00 BST): Not filled in").native).click_and_hold.perform

    drivers(:one).update!(name: "Alexandra")
    sleep 1 # the refresh would have landed by now
    assert_selector "[data-lane='Alex']"

    mouse.release.perform
    assert_selector "[data-lane='Alexandra']"
    assert_selector :button, "Alexandra 08:00 UTC (09:00 BST): Open"
  end

  # Two windows, as in LiveUpdatesTest: the devcontainer's selenium grid has one browser slot.
  test "while one tab sets Availability, another shows Someone else is editing and its edits are refused" do
    visit race_driver_availabilities_url(@race, tool: "open")
    teammate = current_window

    within_window open_new_window do
      visit race_driver_availabilities_url(@race, tool: "blocked")
      assert_no_text "Someone else is editing"
      mouse = page.driver.browser.action
      mouse.move_to(find(:button, "Alex 08:00 UTC (09:00 BST): Not filled in").native).click_and_hold.perform

      within_window(teammate) do
        assert_text "Someone else is editing"
        assert_no_difference("DriverAvailability.count") do
          find(:button, "Alex 10:00 UTC (11:00 BST): Not filled in").click
          assert_selector :button, "Alex 10:00 UTC (11:00 BST): Not filled in"
          sleep 0.5 # no save goes out
        end
      end

      mouse.release.perform
      assert_selector :button, "Alex 08:00 UTC (09:00 BST): Blocked"
      within("#save_status") { assert_text "Saved" }
    end

    within_window(teammate) do
      assert_no_text "Someone else is editing"
      assert_selector :button, "Alex 08:00 UTC (09:00 BST): Blocked"
      find(:button, "Alex 10:00 UTC (11:00 BST): Not filled in").click
      assert_selector :button, "Alex 10:00 UTC (11:00 BST): Open"
      within("#save_status") { assert_text "Saved" }
    end
  end

  test "an edit that loses the race for the lock is undone and says Someone else is editing" do
    visit race_driver_availabilities_url(@race, tool: "open")
    EditLock.insert({ race_id: @race.id, holder: "another tab", active_at: Time.current }) # no live refresh (like EditLock.take); taken without this page hearing of it

    assert_no_difference("DriverAvailability.count") do
      find(:button, "Alex 08:00 UTC (09:00 BST): Not filled in").click
      within("#save_status") { assert_text "Someone else is editing" }
    end
    assert_selector :button, "Alex 08:00 UTC (09:00 BST): Not filled in"
  end

  test "a Stint warns when its Driver isn't open for it, but is still saved" do
    visit race_stints_url(@race)
    within("#stint_1") { assert_text "Alex isn't open for all of this Stint" }

    visit race_driver_availabilities_url(@race, tool: "open")
    find(:button, "Alex 08:00 UTC (09:00 BST): Not filled in").drag_to find(:button, "Alex 08:30 UTC (09:30 BST): Not filled in")
    assert_selector :button, "Alex 08:30 UTC (09:30 BST): Open"

    visit race_stints_url(@race)
    within("#stint_1") { assert_no_text "isn't open" }
  end

  private

  def lane_names = all("[data-lane]").map { it["data-lane"] }

  def pick_you(name)
    select name, from: "Who are you?"
    click_on "Set"
    assert_text(/#{name} \(you\)/i)
  end

  # Holds each Availability save until the test calls window.saves[n]().
  def hold_saves
    page.execute_script(<<~JS)
      window.saves = []
      const fetch = window.fetch
      window.fetch = (...args) => args[1]?.method === "POST" && String(args[0]).endsWith("/availability")
        ? new Promise((resolve) => window.saves.push(() => resolve(fetch(...args))))
        : fetch(...args)
    JS
  end
end

class UnassignAllStintsSystemTest < ApplicationSystemTestCase
  setup { @race = races(:one) }

  test "Unassign all Stints asks in the page first (Esc cancels), clears every Driver, and Undo puts them back" do
    visit race_driver_availabilities_url(@race, edit: "stints")

    click_on "Unassign all Stints"
    within("dialog[open]") do
      assert_text "Unassign all 1 Stint?"
      assert_text "Every Stint moves to Unassigned, for everyone with the Share Link. " \
                  "Availability stays as it is. You can undo this straight afterwards."
    end
    page.send_keys(:escape)
    assert_no_selector "dialog[open]"
    assert_equal drivers(:one), stints(:one).reload.driver

    click_on "Unassign all Stints"
    within("dialog[open]") { click_on "Unassign all" }
    within("[role=status]#undo_toast") { assert_text "1 Stint unassigned." }
    assert_button "Unassign all Stints", disabled: true
    assert_nil stints(:one).reload.driver

    within("#undo_toast") { click_on "Undo" }
    assert_text "Drivers put back."
    assert_button "Unassign all Stints", disabled: false
    assert_equal drivers(:one), stints(:one).reload.driver
  end
end

# Edit Stints: drag a Stint to another lane, or click it for the side panel.
class EditStintsTest < ApplicationSystemTestCase
  setup do
    @race = races(:one)
    @ann = @race.drivers.create!(name: "Ann", colour: "#22c55e")
    @ann.reference_laps.create!(time_of_day_period: time_of_day_periods(:morning), fuel_mode: "standard", lap_time: "1:50.0")
    slot = DriverAvailability.slot_start(Schedule.for(@race).stints[1].start_at)
    @race.driver_availabilities.create!(driver: @ann, status: "tentative", window_start_at: slot, window_end_at: slot + DriverAvailability::SLOT)
  end

  test "clicking a Stint selects it and shows it in the side panel, whose Driver buttons show Availability and assign it" do
    visit race_driver_availabilities_url(@race, edit: "stints")
    assert_no_selector "[popover]:not(#page_menu)", visible: :all
    within("[data-lane='Alex']") { assert_selector "button[data-warning]", text: "1" } # Alex isn't open for it: red bottom edge
    within("#stint_panel") { assert_text "Click a Stint to edit it" }

    click_on "1", exact: true
    assert_selector "[data-lane='Alex'] button[data-selected]", text: "1"
    within("#stint_panel") do
      assert_text "Stint 1"
      assert_text "Alex isn't open for all of this Stint"
      assert_button "Ann Tentative"
      assert_no_text "Click a Stint"
    end
    find("[data-lane='Unassigned']").click_on "2", exact: true
    within("#stint_panel") do
      assert_text "Stint 2"
      assert_no_text "Stint 1"
      assert_button "Alex Not filled in"
      click_on "Ann Tentative"
    end

    within("[data-lane='Ann']") { assert_text "1 Stint"; assert_selector :button, "2", exact_text: true }
    within("#stint_panel") { assert_text "Ann isn't open for all of this Stint" } # still showing Stint 2
    assert_selector "[data-lane='Ann'] button[data-selected]", text: "2"
    assert_selector "#stint_panel h3", count: 1, visible: :all # no panels for the other Stints
    assert_equal @ann, @race.stints.find_by(number: 2).driver
  end

  test "the side panel shows the Stint's times in the chosen clock" do
    visit race_driver_availabilities_url(@race, edit: "stints")
    planned = Schedule.for(@race).stints.first
    select "Alex", from: "Who are you?"
    click_on "Set"
    assert_button "My Local Time"
    click_on "1", exact: true
    within("#stint_panel") do
      assert_text(/Stint 1 · #{planned.laps} laps$/)
      assert_text "#{planned.start_at.strftime("%H:%M")} → #{planned.end_at.strftime("%H:%M")}"
      assert_no_field "Pace Adjustment"
      assert_no_text "Time of Day"
    end

    click_on "My Local Time"
    local = [ planned.start_at, planned.end_at ].map { it.in_time_zone(drivers(:one).time_zone).strftime("%H:%M") }
    within("#stint_panel") { assert_text local.join(" → ") }
  end

  test "a live refresh keeps the selected Stint and shows its new values; a removed Stint clears the panel" do
    visit race_driver_availabilities_url(@race, edit: "stints")
    last = Schedule.for(@race).stints.last.number
    click_on last.to_s, exact: true
    within("#stint_panel") { assert_text "Stint #{last}"; assert_unchecked_field "New tyres at the start of this Stint" }

    @race.stints.create!(number: last, change_tyres: true)
    within("#stint_panel") { assert_checked_field "New tyres at the start of this Stint" }
    assert_selector "button[data-selected]", text: last

    @race.update!(race_duration: 6.hours)
    within("#stint_panel") { assert_text "Click a Stint to edit it."; assert_no_text "Stint #{last}" }
    assert_no_selector "button[data-selected]"
  end

  test "a panel that can't load says so, and the Stint can be clicked again" do
    visit race_driver_availabilities_url(@race, edit: "stints")
    page.execute_script("window.realFetch = window.fetch; window.fetch = () => Promise.reject(new TypeError('offline'))")
    click_on "1", exact: true
    within("#stint_panel") { assert_text "Couldn't load this Stint. Click it to try again." }
    assert_selector "button[data-selected]", text: "1"

    page.execute_script("window.fetch = () => Promise.resolve(new Response(null, { status: 429 }))")
    click_on "2", exact: true
    within("#stint_panel") { assert_text "Couldn't load this Stint. Click it to try again." }

    page.execute_script("window.fetch = window.realFetch")
    click_on "2", exact: true
    within("#stint_panel") { assert_text "Stint 2" }
  end

  test "a Driver refused in the side panel says why there" do
    @race.drivers.create!(name: "Bea", colour: "#3b82f6") # no Reference Laps
    visit race_driver_availabilities_url(@race, edit: "stints")
    click_on "2", exact: true
    within("#stint_panel") do
      click_on "Bea Not filled in"
      assert_text "Not saved: Driver needs a standard Reference Lap first"
      click_on "Ann Tentative"
      assert_no_text "Not saved"
    end
    within("[data-lane='Ann']") { assert_selector :button, "2", exact_text: true }
  end

  test "clicking another Stint straight after a panel change still saves it" do
    visit race_driver_availabilities_url(@race, edit: "stints")
    click_on "1", exact: true
    within("#stint_panel") do
      find("label", text: "Fuel-save").click
      check "New tyres at the start of this Stint" # waits for the first to save
    end
    click_on "2", exact: true
    within("#stint_panel") { assert_text "Stint 2" }
    assert_equal [ "fuel_save", true ], stints(:one).reload.then { [ it.fuel_mode, it.change_tyres ] }
    within("#save_status") { assert_text "All changes saved" }
  end

  test "a Stint can be assigned from the side panel by keyboard" do
    visit race_driver_availabilities_url(@race, edit: "stints")
    find("[data-lane='Unassigned']").find(:button, "2", exact_text: true).send_keys(:enter)
    within("#stint_panel") do
      assert_text "Stint 2"
      find_button("Ann Tentative").send_keys(:enter)
    end
    within("[data-lane='Ann']") { assert_selector :button, "2", exact_text: true }
    assert_equal @ann, @race.stints.find_by(number: 2).driver
  end

  test "panel fields autosave like the grid" do
    visit race_driver_availabilities_url(@race, edit: "stints")
    click_on "1", exact: true
    within("#stint_panel") do
      find("label", text: "Fuel-save").click
      assert_text "Saved"
    end
    assert_equal "fuel_save", stints(:one).reload.fuel_mode
    within("[role=status]#undo_toast") { assert_text "Stint 1: Fuel Mode → fuel-save"; click_on "Undo" }
    within("#stint_panel") { assert_checked_field "Standard", visible: :all } # still selected, showing the undone value
    assert_equal "standard", stints(:one).reload.fuel_mode
  end

  test "dragging a Stint to another lane assigns it at once, with one save" do
    visit race_driver_availabilities_url(@race, edit: "stints")
    hold_saves("stints")

    find("[data-lane='Unassigned']").find(:button, "2", exact_text: true).drag_to find("[data-lane='Ann']")
    within("[data-lane='Ann']") { assert_selector :button, "2", exact_text: true } # before the save lands
    assert_equal 1, page.evaluate_script("window.saves.length")
    assert_nil @race.stints.find_by(number: 2)&.driver

    page.execute_script("window.saves[0]()")
    within("#save_status") { assert_text "Saved" }
    within("[data-lane='Ann']") { assert_text "1 Stint" } # the page catches up
    assert_selector "[role=status]#undo_toast", text: "Stint 2: Driver → Ann"
    assert_equal @ann, @race.stints.find_by(number: 2).driver
  end

  test "a mode and status picked while the page catches up after a drop are kept" do
    visit race_driver_availabilities_url(@race, edit: "stints")
    hold_page_loads
    find("[data-lane='Unassigned']").find(:button, "2", exact_text: true).drag_to find("[data-lane='Ann']")
    within("#save_status") { assert_text "Saved" }

    click_on "Done"
    click_on "Blocked"
    page.execute_script("window.loads.forEach((load) => load())") # the page loaded for the URL as it was at the drop
    assert_selector "#undo_toast"

    assert_selector "[role=switch][aria-checked=false]"
    assert_text "Setting Blocked."
    assert_no_selector "button[name=to][disabled]" # the half-hours can be set
    assert_current_path(/tool=blocked/)
  end

  test "dragging a Stint to Unassigned unassigns it; back onto its own lane changes nothing" do
    visit race_driver_availabilities_url(@race, edit: "stints")
    stint = find("[data-lane='Alex']").find(:button, "1", exact_text: true)

    stint.drag_to find("[data-lane='Alex']")
    within("[data-lane='Alex']") { assert_selector :button, "1", exact_text: true }
    assert_equal drivers(:one), stints(:one).reload.driver

    stint.drag_to find("[data-lane='Unassigned']")
    within("[data-lane='Unassigned']") { assert_selector :button, "1", exact_text: true }
    within("#save_status") { assert_text "Saved" }
    assert_nil stints(:one).reload.driver
  end

  test "a small movement on a Stint is a click, not a drag" do
    visit race_driver_availabilities_url(@race, edit: "stints")
    stint = find("[data-lane='Unassigned']").find(:button, "2", exact_text: true)
    page.driver.browser.action.move_to(stint.native).click_and_hold.move_by(2, 1).release.perform

    within("#stint_panel") { assert_text "Stint 2" }
    within("[data-lane='Unassigned']") { assert_selector :button, "2", exact_text: true }
  end

  test "while a Stint is dragged, the lane under it shows the verdict, and the Stint moves only up and down" do
    visit race_driver_availabilities_url(@race, edit: "stints")
    stint = find("[data-lane='Unassigned']").find(:button, "2", exact_text: true)
    mouse = page.driver.browser.action
    left = -> { page.evaluate_script("arguments[0].getBoundingClientRect().left", stint) }
    before = left.call
    mouse.move_to(stint.native).click_and_hold.move_to(find("[data-lane='Ann'] form").native).perform

    within("[data-lane='Ann']") { assert_text "Tentative for part" }
    assert_equal before, left.call
    assert_selector "[data-lane='Ann'][data-drop='tentative']"

    mouse.move_to(find("[data-lane='Unassigned']").native).perform
    within("[data-lane='Unassigned']") { assert_text "No Driver" }
    assert_no_selector "[data-lane='Ann'][data-drop]"

    mouse.release.perform
    within("[data-lane='Unassigned']") { assert_text "need a Driver" }
    within("#stint_panel") { assert_text "Click a Stint to edit it." } # a drag isn't a click
  end

  test "a failed drop moves the Stint back and says so" do
    visit race_driver_availabilities_url(@race, edit: "stints")
    page.execute_script("window.fetch = () => Promise.reject(new TypeError('offline'))")

    find("[data-lane='Unassigned']").find(:button, "2", exact_text: true).drag_to find("[data-lane='Ann']")
    within("#save_status") { assert_text "Your change wasn't saved" }
    within("[data-lane='Unassigned']") { assert_selector :button, "2", exact_text: true }
    within("[data-lane='Ann']") { assert_no_selector :button, "2", exact_text: true }
    assert_nil @race.stints.find_by(number: 2)&.driver
  end

  test "a drop the server refuses moves the Stint back and says why" do
    @race.drivers.create!(name: "Bea", colour: "#3b82f6") # no Reference Laps
    visit race_driver_availabilities_url(@race, edit: "stints")

    find("[data-lane='Unassigned']").find(:button, "2", exact_text: true).drag_to find("[data-lane='Bea']")
    within("#save_status") { assert_text "Not saved: Driver needs a standard Reference Lap first" }
    within("[data-lane='Unassigned']") { assert_selector :button, "2", exact_text: true }
    assert_nil @race.stints.find_by(number: 2)&.driver
  end

  test "dragging a Stint holds the lock, so another tab shows Someone else is editing and can't drag" do
    visit race_driver_availabilities_url(@race, edit: "stints")
    teammate = current_window

    within_window open_new_window do
      visit race_driver_availabilities_url(@race, edit: "stints")
      mouse = page.driver.browser.action
      mouse.move_to(find("[data-lane='Unassigned']").find(:button, "2", exact_text: true).native)
           .click_and_hold.move_to(find("[data-lane='Ann'] form").native).perform

      within_window(teammate) do
        assert_text "Someone else is editing"
        find("[data-lane='Alex']").find(:button, "1", exact_text: true).drag_to find("[data-lane='Ann']")
        within("[data-lane='Alex']") { assert_selector :button, "1", exact_text: true }
        sleep 0.5 # no save goes out
        assert_equal drivers(:one), stints(:one).reload.driver
      end

      mouse.release.perform
      within("#save_status") { assert_text "Saved" }
    end

    within_window(teammate) do
      assert_no_text "Someone else is editing"
      within("[data-lane='Ann']") { assert_selector :button, "2", exact_text: true }
    end
    assert_equal @ann, @race.stints.find_by(number: 2).driver
  end

  test "a Stint drop that loses the race for the lock moves back and says Someone else is editing" do
    visit race_driver_availabilities_url(@race, edit: "stints")
    mouse = page.driver.browser.action
    mouse.move_to(find("[data-lane='Unassigned']").find(:button, "2", exact_text: true).native).click_and_hold.perform
    EditLock.insert({ race_id: @race.id, holder: "another tab", active_at: Time.current }) # no live refresh (like EditLock.take); taken just before this tab's take
    mouse.move_to(find("[data-lane='Ann'] form").native).release.perform

    within("#save_status") { assert_text "Someone else is editing" }
    within("[data-lane='Unassigned']") { assert_selector :button, "2", exact_text: true }
    assert_nil @race.stints.find_by(number: 2)&.driver
  end

  test "side-panel clicks and autosaves are refused while another tab edits" do
    visit race_driver_availabilities_url(@race, edit: "stints")
    click_on "1", exact: true
    EditLock.insert({ race_id: @race.id, holder: "another tab", active_at: Time.current }) # no live refresh, like EditLock.take

    within("#stint_panel") { click_on "Unassigned" }
    within("#save_status") { assert_text "Someone else is editing" }
    assert_equal drivers(:one), stints(:one).reload.driver

    within("#stint_panel") do
      find("label", text: "Fuel-save").click
      assert_text "Not saved: Someone else is editing"
    end
    assert_equal "standard", stints(:one).reload.fuel_mode

    EditLock.delete_all
    within("#stint_panel") { click_on "Unassigned" }
    within("#save_status") { assert_no_text "Someone else is editing" }
    assert_nil stints(:one).reload.driver
  end

  private

  def hold_saves(path)
    page.execute_script(<<~JS)
      window.saves = []
      const fetch = window.fetch
      window.fetch = (...args) => String(args[0]).includes("#{path}") && args[1]?.method === "PATCH"
        ? new Promise((resolve) => window.saves.push(() => resolve(fetch(...args))))
        : fetch(...args)
    JS
  end
end
