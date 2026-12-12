require "application_system_test_case"

# The Schedule at a phone's width: a Stint list, Fair Share chips, and a bottom sheet to edit a Stint.
# Race one as in StintsTest: Alex on Stint 1, 29 laps of 2:00.707 from 08:00.
class PhoneScheduleTest < ApplicationSystemTestCase
  setup do
    @race = races(:one)
    @race.drivers.create!(name: "Jo").reference_laps.create!(time_of_day_period: time_of_day_periods(:morning), fuel_mode: "standard", lap_time: "1:50.0")
    page.current_window.resize_to(390, 844) # one window: the grid has a single browser slot
  end

  teardown { page.current_window.resize_to(1400, 1400) }

  test "phone widths show the Stint list, not the desktop rows" do
    visit race_stints_url(@race)

    assert_no_selector "#stint_1"
    within "#phone_stint_1" do
      assert_text "08:00\n08:59"
      assert_text "1"
      assert_text "ALEX"
      assert_text "29 laps · Standard"
      assert_text "Morning"
    end
    assert_selector "#fair_share ul.overflow-x-auto"
    within("#fair_share") { assert_text(/ALEX\s+1 Stint · \d+ laps\s+(Fair Share met|Below Fair Share)/) }
  end

  test "tapping a Stint opens the sheet; changes autosave and Done saves a pending Pace Adjustment" do
    visit race_stints_url(@race)

    find("#phone_stint_1").click
    within "#sheet_1" do
      assert_text(/Lap Time\s+2:00.707/)
      assert_text(/Alex's time\s+09:00–09:59 BST/)
      select "Jo", from: "Driver"
    end

    # 29 × 110 + 74 = 3264 s; the sheet stays open across the refresh
    within("#phone_stint_2") { assert_text "08:54\n" }
    within "#sheet_1" do
      assert_select "Driver", selected: "Jo"
      fill_in "Pace Adj. (s)", with: "1"
      click_on "Done"
    end

    assert_no_selector "#sheet_1"
    assert_text(/Stint 1: Pace Adjustment → 1/)
  end
end
