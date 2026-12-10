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
    within("[data-lane='Alex']") { assert_text "1 Stint"; assert_text "#1" }
    within("[data-lane='Unassigned']") { assert_text "#{unassigned} need a Driver"; assert_text "#2" }

    select "Ann", from: "Who are you?"
    click_on "Set"
    within("[data-lane='Ann']") { assert_text "Ann (you)"; assert_text "0 Stints" }
    assert_equal [ "Ann", "Alex", "Unassigned" ], all("[data-lane]").map { it["data-lane"] }
  end

  test "the time row switches between Real Time (UTC) and My Local Time, under the in-game Time of Day row" do
    visit race_driver_availabilities_url(@race)
    select "Alex", from: "Who are you?"
    click_on "Set"

    within("#time_rows") do
      assert_text "Time of Day"
      assert_selector "[data-real-time]", text: "08:00", match: :first
      click_on "My Local Time (BST)"
      assert_selector "[data-real-time]", text: "09:00", match: :first
      click_on "Real Time (UTC)"
      assert_selector "[data-real-time]", text: "08:00", match: :first
    end
  end

  test "clicking a half-hour paints it with the chosen status, and Clear removes it" do
    visit race_driver_availabilities_url(@race)

    click_on "Tentative"
    assert_current_path(/status=tentative/)
    find(:button, "Alex 08:00 UTC (09:00 BST): Not set").click
    assert_selector :button, "Alex 08:00 UTC (09:00 BST): Tentative"

    click_on "Clear"
    assert_current_path(/status=clear/) # the tool is picked before painting
    find(:button, "Alex 08:00 UTC (09:00 BST): Tentative").click
    assert_selector :button, "Alex 08:00 UTC (09:00 BST): Not set"
  end

  test "dragging along a lane paints the whole range" do
    visit race_driver_availabilities_url(@race)

    find(:button, "Alex 08:00 UTC (09:00 BST): Not set").drag_to find(:button, "Alex 09:00 UTC (10:00 BST): Not set")
    assert_selector :button, "Alex 09:00 UTC (10:00 BST): Open"
    assert_selector :button, "Alex 08:30 UTC (09:30 BST): Open"
    assert_selector :button, "Alex 08:00 UTC (09:00 BST): Open"
    assert_selector :button, "Alex 09:30 UTC (10:30 BST): Not set"
  end

  test "a Stint warns when its Driver isn't open for it, but is still saved" do
    visit race_stints_url(@race)
    within("#stint_1") { assert_text "Alex isn't open for all of this Stint" }

    visit race_driver_availabilities_url(@race)
    find(:button, "Alex 08:00 UTC (09:00 BST): Not set").drag_to find(:button, "Alex 08:30 UTC (09:30 BST): Not set")
    assert_selector :button, "Alex 08:30 UTC (09:30 BST): Open"

    visit race_stints_url(@race)
    within("#stint_1") { assert_no_text "isn't open" }
  end
end

class UnassignAllStintsSystemTest < ApplicationSystemTestCase
  setup { @race = races(:one) }

  test "Unassign all Stints asks first, clears every Driver, and Undo puts them back" do
    visit race_driver_availabilities_url(@race)

    dismiss_confirm("Move 1 Stint to Unassigned? This affects everyone with the Race Link. " \
                    "Availability, Fuel Mode, tyres and Pace Adjustments stay.") { click_on "Unassign all Stints" }
    assert_equal drivers(:one), stints(:one).reload.driver

    accept_confirm { click_on "Unassign all Stints" }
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

  test "clicking a Stint opens its panel, whose Driver buttons show Availability and assign it" do
    visit race_driver_availabilities_url(@race)
    click_link "Stints", href: /tool=stints/
    within("[data-lane='Alex']") { assert_text "#1 ⚠" } # Alex isn't open for it

    click_on "#1 ⚠", exact: true
    within("[popover]:popover-open") do
      assert_text "Stint 1"
      assert_text "Alex isn't open for all of this Stint"
      assert_button "Ann: Tentative"
    end
    find("[data-lane='Unassigned']").click_on "#2", exact: true
    within("[popover]:popover-open") do
      assert_text "Stint 2"
      assert_button "Alex: Not set"
      click_on "Ann: Tentative"
    end

    within("[data-lane='Ann']") { assert_text "1 Stint"; assert_text "#2" }
    within("[popover]:popover-open") { assert_text "Ann isn't open for all of this Stint" } # the panel stays open
    assert_equal @ann, @race.stints.find_by(number: 2).driver
  end

  test "panel fields autosave like the grid" do
    visit race_driver_availabilities_url(@race, tool: "stints")
    click_on "#1 ⚠", exact: true
    within("[popover]:popover-open") do
      select "fuel-save", from: "Fuel Mode"
      assert_text "Saved"
    end
    assert_equal "fuel_save", stints(:one).reload.fuel_mode
  end

  test "dragging a Stint to another lane reassigns it" do
    visit race_driver_availabilities_url(@race, tool: "stints")

    find("[data-lane='Unassigned']").find(:button, "#2", exact_text: true).drag_to find("[data-lane='Ann']")
    within("[data-lane='Ann']") { assert_text "#2" }
    assert_equal @ann, @race.stints.find_by(number: 2).driver
  end

  test "while a Stint is dragged over a lane, the lane says whether that Driver is open for it" do
    visit race_driver_availabilities_url(@race, tool: "stints")

    page.execute_script(<<~JS) # Selenium can't pause mid-drag: start it and hover a lane by hand
      const stint = [ ...document.querySelectorAll("[data-lane='Unassigned'] button") ].find((b) => b.textContent === "#2")
      const dataTransfer = new DataTransfer()
      stint.dispatchEvent(new DragEvent("dragstart", { bubbles: true, dataTransfer }))
      document.querySelector("[data-lane='Ann']").dispatchEvent(new DragEvent("dragover", { bubbles: true, cancelable: true, dataTransfer }))
    JS
    within("[data-lane='Ann']") { assert_text "Tentative for Stint 2" }
  end
end
