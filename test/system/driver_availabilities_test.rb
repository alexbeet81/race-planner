require "application_system_test_case"

# Race one: Green Flag 08:00 UTC, 24h. Alex is in Europe/London (BST in September).
class DriverAvailabilitiesTest < ApplicationSystemTestCase
  setup do
    @race = races(:one)
    @driver = drivers(:one)
  end

  test "the grid covers the Race in 30-minute slots, in Real Time and each Driver's Local Time" do
    visit race_driver_availabilities_url(@race)

    assert_selector :button, "Alex 08:00 UTC (09:00 BST): Unassigned"
    assert_selector :button, "Alex 07:30 UTC (08:30 BST): Unassigned"
    assert_selector "[id^='slot_#{@driver.id}_']", count: 48
  end

  test "clicking a slot cycles its status" do
    visit race_driver_availabilities_url(@race)

    find(:button, "Alex 08:00 UTC (09:00 BST): Unassigned").click
    find(:button, "Alex 08:00 UTC (09:00 BST): Open").click
    find(:button, "Alex 08:00 UTC (09:00 BST): Tentative").click
    find(:button, "Alex 08:00 UTC (09:00 BST): Blocked").click
    assert_selector :button, "Alex 08:00 UTC (09:00 BST): Unassigned"
  end

  test "a Stint warns when its Driver isn't open for it, but is still saved" do
    visit race_stints_url(@race)
    within("#stint_1") { assert_text "Alex isn't open for all of this Stint" }

    visit race_driver_availabilities_url(@race)
    find(:button, "Alex 08:00 UTC (09:00 BST): Unassigned").click
    find(:button, "Alex 08:30 UTC (09:30 BST): Unassigned").click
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
