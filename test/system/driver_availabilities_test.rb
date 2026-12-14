require "application_system_test_case"

# Race one: Green Flag 08:00 UTC, 24h. Alex is in Europe/London (BST in September).
class DriverAvailabilitiesTest < ApplicationSystemTestCase
  setup do
    @race = races(:one)
    @driver = drivers(:one)
  end

  test "lanes for each Driver plus Unassigned, your lane first, with Stints on top" do
    @race.drivers.create!(name: "Ann", colour: "#22c55e")
    unassigned = Schedule.for(@race).stints.count { !it.driver }

    visit race_driver_availabilities_url(@race)
    assert_equal [ "Alex", "Ann", "Unassigned" ], all("[data-lane]").map { it["data-lane"] }
    within("[data-lane='Alex']") { assert_text "1 Stint"; assert_selector :button, "1", exact_text: true }
    within("[data-lane='Unassigned']") { assert_text "#{unassigned} need a Driver"; assert_selector :button, "2", exact_text: true }

    select "Ann", from: "Who are you?"
    click_on "Set"
    within("[data-lane='Ann']") { assert_text "ANN (YOU)"; assert_text "0 Stints" }
    assert_equal [ "Ann", "Alex", "Unassigned" ], all("[data-lane]").map { it["data-lane"] }
  end

  test "the toolbar's clock switch changes the time labels (every 2 hours) without loading the page" do
    visit race_driver_availabilities_url(@race)
    select "Alex", from: "Who are you?"
    click_on "Set"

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

  test "one tool row, Stints by default, switches tool without loading the page and a reload keeps it" do
    visit race_driver_availabilities_url(@race)
    assert_equal %w[Stints Open Tentative Blocked Clear], all("[data-lanes-tool-param]").map(&:text)
    assert_selector "[data-lanes-tool-param][aria-pressed=true]", text: "Stints"
    assert_selector :button, "Alex 08:00 UTC (09:00 BST): Not set", disabled: true

    page.execute_script("window.notReloaded = true")
    click_on "Blocked"
    assert_selector "[data-lanes-tool-param][aria-pressed=true]", text: "Blocked"
    assert_current_path(/tool=blocked/)
    assert page.evaluate_script("window.notReloaded")

    refresh
    assert_selector "[data-lanes-tool-param][aria-pressed=true]", text: "Blocked"
  end

  test "Driver names are tags outlined in their colour" do
    visit race_driver_availabilities_url(@race)
    within("[data-lane='Alex']") { assert_selector "[data-driver-tag][style*='border-color: #{drivers(:one).colour}']", text: "ALEX" }
  end

  test "clicking a half-hour sets it to the chosen status, and Clear removes it" do
    visit race_driver_availabilities_url(@race)

    click_on "Tentative"
    assert_current_path(/tool=tentative/)
    find(:button, "Alex 08:00 UTC (09:00 BST): Not set").click
    assert_selector :button, "Alex 08:00 UTC (09:00 BST): Tentative"

    click_on "Clear"
    assert_current_path(/tool=clear/) # the tool is picked before setting
    find(:button, "Alex 08:00 UTC (09:00 BST): Tentative").click
    assert_selector :button, "Alex 08:00 UTC (09:00 BST): Not set"
  end

  test "dragging along a lane sets the whole range" do
    visit race_driver_availabilities_url(@race, tool: "open")

    find(:button, "Alex 08:00 UTC (09:00 BST): Not set").drag_to find(:button, "Alex 09:00 UTC (10:00 BST): Not set")
    assert_selector :button, "Alex 09:00 UTC (10:00 BST): Open"
    assert_selector :button, "Alex 08:30 UTC (09:30 BST): Open"
    assert_selector :button, "Alex 08:00 UTC (09:00 BST): Open"
    assert_selector :button, "Alex 09:30 UTC (10:30 BST): Not set"
  end

  test "a drag colours the half-hours before the save lands, either way round, and sends one save" do
    visit race_driver_availabilities_url(@race, tool: "blocked")
    page.execute_script("window.notReloaded = true")
    hold_saves

    find(:button, "Alex 09:00 UTC (10:00 BST): Not set").drag_to find(:button, "Alex 08:00 UTC (09:00 BST): Not set")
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
      find(:button, "Alex 08:00 UTC (09:00 BST): Not set").click
      within("#save_status") { assert_text "Your change wasn't saved" }
    end
    assert_selector :button, "Alex 08:00 UTC (09:00 BST): Not set"
  end

  test "a teammate's change during your drag appears only after your save" do
    visit race_driver_availabilities_url(@race, tool: "open")
    mouse = page.driver.browser.action
    mouse.move_to(find(:button, "Alex 08:00 UTC (09:00 BST): Not set").native).click_and_hold.perform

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
      mouse.move_to(find(:button, "Alex 08:00 UTC (09:00 BST): Not set").native).click_and_hold.perform

      within_window(teammate) do
        assert_text "Someone else is editing"
        assert_no_difference("DriverAvailability.count") do
          find(:button, "Alex 10:00 UTC (11:00 BST): Not set").click
          assert_selector :button, "Alex 10:00 UTC (11:00 BST): Not set"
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
      find(:button, "Alex 10:00 UTC (11:00 BST): Not set").click
      assert_selector :button, "Alex 10:00 UTC (11:00 BST): Open"
      within("#save_status") { assert_text "Saved" }
    end
  end

  test "an edit that loses the race for the lock is undone and says Someone else is editing" do
    visit race_driver_availabilities_url(@race, tool: "open")
    EditLock.insert({ race_id: @race.id, holder: "another tab", active_at: Time.current }) # no live refresh (like EditLock.take); taken without this page hearing of it

    assert_no_difference("DriverAvailability.count") do
      find(:button, "Alex 08:00 UTC (09:00 BST): Not set").click
      within("#save_status") { assert_text "Someone else is editing" }
    end
    assert_selector :button, "Alex 08:00 UTC (09:00 BST): Not set"
  end

  test "a Stint warns when its Driver isn't open for it, but is still saved" do
    visit race_stints_url(@race)
    within("#stint_1") { assert_text "Alex isn't open for all of this Stint" }

    visit race_driver_availabilities_url(@race, tool: "open")
    find(:button, "Alex 08:00 UTC (09:00 BST): Not set").drag_to find(:button, "Alex 08:30 UTC (09:30 BST): Not set")
    assert_selector :button, "Alex 08:30 UTC (09:30 BST): Open"

    visit race_stints_url(@race)
    within("#stint_1") { assert_no_text "isn't open" }
  end

  private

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
    visit race_driver_availabilities_url(@race)

    within("#lane_tools") { click_on "Unassign all Stints" }
    within("dialog[open]") do
      assert_text "Unassign all 1 Stint?"
      assert_text "Every Stint moves to Unassigned, for everyone with the Share Link. " \
                  "Availability, Fuel Mode, tyres and Pace Adjustments stay as they are."
    end
    page.send_keys(:escape)
    assert_no_selector "dialog[open]"
    assert_equal drivers(:one), stints(:one).reload.driver

    within("#lane_tools") { click_on "Unassign all Stints" }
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

# The Stints tool: drag a Stint to another lane, or click it for the side panel.
class AvailabilityStintsToolTest < ApplicationSystemTestCase
  setup do
    @race = races(:one)
    @ann = @race.drivers.create!(name: "Ann", colour: "#22c55e")
    @ann.reference_laps.create!(time_of_day_period: time_of_day_periods(:morning), fuel_mode: "standard", lap_time: "1:50.0")
    slot = DriverAvailability.slot_start(Schedule.for(@race).stints[1].start_at)
    @race.driver_availabilities.create!(driver: @ann, status: "tentative", window_start_at: slot, window_end_at: slot + DriverAvailability::SLOT)
  end

  test "clicking a Stint selects it and shows it in the side panel, whose Driver buttons show Availability and assign it" do
    visit race_driver_availabilities_url(@race) # the Stints tool is the default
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
    assert_equal @ann, @race.stints.find_by(number: 2).driver
  end

  test "the side panel shows the Stint's times in the chosen clock" do
    visit race_driver_availabilities_url(@race)
    planned = Schedule.for(@race).stints.first
    click_on "1", exact: true
    within("#stint_panel") { assert_text "#{planned.start_at.strftime("%H:%M")} → #{planned.end_at.strftime("%H:%M")} UTC" }

    select "Alex", from: "Who are you?"
    click_on "Set"
    click_on "1", exact: true
    click_on "My Local Time"
    local = [ planned.start_at, planned.end_at ].map { it.in_time_zone(drivers(:one).time_zone) }
    within("#stint_panel") { assert_text "#{local[0].strftime("%H:%M")} → #{local[1].strftime("%H:%M BST")}" }
  end

  test "a Stint can be assigned from the side panel by keyboard" do
    visit race_driver_availabilities_url(@race)
    find("[data-lane='Unassigned']").find(:button, "2", exact_text: true).send_keys(:enter)
    within("#stint_panel") do
      assert_text "Stint 2"
      find_button("Ann Tentative").send_keys(:enter)
    end
    within("[data-lane='Ann']") { assert_selector :button, "2", exact_text: true }
    assert_equal @ann, @race.stints.find_by(number: 2).driver
  end

  test "panel fields autosave like the grid" do
    visit race_driver_availabilities_url(@race, tool: "stints")
    click_on "1", exact: true
    within("#stint_panel") do
      find("label", text: "Fuel-save").click
      assert_text "Saved"
    end
    assert_equal "fuel_save", stints(:one).reload.fuel_mode
    assert_selector "[role=status]#undo_toast", text: "Stint 1: Fuel Mode → fuel-save"
  end

  test "dragging a Stint to another lane assigns it at once, with one save" do
    visit race_driver_availabilities_url(@race, tool: "stints")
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

  test "a tool picked while the page catches up after a drop is kept" do
    visit race_driver_availabilities_url(@race, tool: "stints")
    hold_page_loads
    find("[data-lane='Unassigned']").find(:button, "2", exact_text: true).drag_to find("[data-lane='Ann']")
    within("#save_status") { assert_text "Saved" }

    click_on "Blocked"
    page.execute_script("window.loads.forEach((load) => load())") # the page loaded for the URL as it was at the drop
    within("[data-lane='Ann']") { assert_text "1 Stint" }

    assert_selector "[data-lanes-tool-param][aria-pressed=true]", text: "Blocked"
    assert_no_selector "button[name=to][disabled]" # the half-hours can be set
    assert_current_path(/tool=blocked/)
  end

  test "dragging a Stint to Unassigned unassigns it; back onto its own lane changes nothing" do
    visit race_driver_availabilities_url(@race, tool: "stints")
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
    visit race_driver_availabilities_url(@race, tool: "stints")
    stint = find("[data-lane='Unassigned']").find(:button, "2", exact_text: true)
    page.driver.browser.action.move_to(stint.native).click_and_hold.move_by(2, 1).release.perform

    within("#stint_panel") { assert_text "Stint 2" }
    within("[data-lane='Unassigned']") { assert_selector :button, "2", exact_text: true }
  end

  test "while a Stint is dragged, the lane under it shows the verdict and a label names the Driver" do
    visit race_driver_availabilities_url(@race, tool: "stints")
    stint = find("[data-lane='Unassigned']").find(:button, "2", exact_text: true)
    mouse = page.driver.browser.action
    mouse.move_to(stint.native).click_and_hold.move_to(find("[data-lane='Ann'] form").native).perform

    within("[data-lane='Ann']") { assert_text "Tentative for part of this Stint" }
    assert_selector "[data-drag-label]", text: "Ann: tentative"
    assert_selector "[data-lane='Ann'][data-drop='tentative']"

    mouse.move_to(find("[data-lane='Unassigned']").native).perform
    assert_selector "[data-drag-label]", text: "Unassigned: no Driver"
    within("[data-lane='Unassigned']") { assert_text "No Driver: this Stint will need one" }
    assert_no_selector "[data-lane='Ann'][data-drop]"

    mouse.release.perform
    assert_no_selector "[data-drag-label]"
  end

  test "a failed drop moves the Stint back and says so" do
    visit race_driver_availabilities_url(@race, tool: "stints")
    page.execute_script("window.fetch = () => Promise.reject(new TypeError('offline'))")

    find("[data-lane='Unassigned']").find(:button, "2", exact_text: true).drag_to find("[data-lane='Ann']")
    within("#save_status") { assert_text "Your change wasn't saved" }
    within("[data-lane='Unassigned']") { assert_selector :button, "2", exact_text: true }
    within("[data-lane='Ann']") { assert_no_selector :button, "2", exact_text: true }
    assert_nil @race.stints.find_by(number: 2)&.driver
  end

  test "a drop the server refuses moves the Stint back and says why" do
    @race.drivers.create!(name: "Bea", colour: "#3b82f6") # no Reference Laps
    visit race_driver_availabilities_url(@race, tool: "stints")

    find("[data-lane='Unassigned']").find(:button, "2", exact_text: true).drag_to find("[data-lane='Bea']")
    within("#save_status") { assert_text "Not saved: Driver needs a standard Reference Lap first" }
    within("[data-lane='Unassigned']") { assert_selector :button, "2", exact_text: true }
    assert_nil @race.stints.find_by(number: 2)&.driver
  end

  test "dragging a Stint holds the lock, so another tab shows Someone else is editing and can't drag" do
    visit race_driver_availabilities_url(@race, tool: "stints")
    teammate = current_window

    within_window open_new_window do
      visit race_driver_availabilities_url(@race, tool: "stints")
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
    visit race_driver_availabilities_url(@race, tool: "stints")
    mouse = page.driver.browser.action
    mouse.move_to(find("[data-lane='Unassigned']").find(:button, "2", exact_text: true).native).click_and_hold.perform
    EditLock.insert({ race_id: @race.id, holder: "another tab", active_at: Time.current }) # no live refresh (like EditLock.take); taken just before this tab's take
    mouse.move_to(find("[data-lane='Ann'] form").native).release.perform

    within("#save_status") { assert_text "Someone else is editing" }
    within("[data-lane='Unassigned']") { assert_selector :button, "2", exact_text: true }
    assert_nil @race.stints.find_by(number: 2)&.driver
  end

  test "side-panel clicks and autosaves are refused while another tab edits" do
    visit race_driver_availabilities_url(@race, tool: "stints")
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
