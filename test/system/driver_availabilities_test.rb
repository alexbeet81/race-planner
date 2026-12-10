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
    find(:button, "Alex 08:00 UTC (09:00 BST): Not set").click
    assert_selector :button, "Alex 08:00 UTC (09:00 BST): Tentative"

    click_on "Clear"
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
