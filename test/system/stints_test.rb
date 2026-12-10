require "application_system_test_case"

# Race one: Green Flag 08:00 UTC at 08:00 Time of Day, 24h, 108.9 L / 3.71 L per lap (29 laps), 74 s pit.
# Alex (Europe/London) is on Stint 1 with a Night Reference Lap of 1:59.5: 2:00.707 in the Morning.
class StintsTest < ApplicationSystemTestCase
  setup do
    @race = races(:one)
    @alex = drivers(:one)
  end

  def add_driver(name, morning_lap = nil)
    @race.drivers.create!(name:).tap do |driver|
      driver.reference_laps.create!(time_of_day_period: time_of_day_periods(:morning), fuel_mode: "standard", lap_time: morning_lap) if morning_lap
    end
  end

  test "the schedule lists every Stint with planned times, laps, In-Laps and the three clocks" do
    visit race_stints_url(@race)

    within "#stint_1" do
      assert_text "Alex"
      assert_text "08:00 · Time of Day 08:00"
      assert_text "Alex 09:00–09:59 BST" # Alex's Local Time
      assert_text "08:59" # 29 × 120.707 + 74 s
      assert_text "29 laps"
      assert_text "In-Lap 29"
    end
    within "#stint_2" do # unassigned, still in every Driver's Local Time
      assert_text "In-Lap 58"
      assert_text "Alex 09:59–"
    end
    assert_selector "[id^='stint_']", minimum: 20
  end

  test "changing a Stint's Driver recalculates later Stints" do
    add_driver "Jo", "1:50.0"
    visit race_stints_url(@race)

    within "#stint_1" do
      select "Jo", from: "Driver" # saves on change
      assert_no_button "Save"
    end

    assert_text "Stint 1: Driver → Jo"
    # 29 × 110 + 74 = 3264 s
    within("#stint_2") { assert_text "Start 08:54" }
  end

  test "recording an Actual End shifts every later Stint" do
    visit race_stints_url(@race)

    within "#stint_1" do
      fill_in "Actual End", with: "09:10\n" # Enter saves
    end
    assert_text "Stint 1: Actual End → 09:10"
    within("#stint_1") { fill_in "Actual Laps", with: "29\n" }

    assert_text "Stint 1: Actual Laps → 29"
    within("#stint_2") { assert_text "Start 09:10" }
  end

  test "the last Stint shows the fuel needed to reach the flag" do
    visit race_stints_url(@race)

    within(all("div[id^='stint_']").last) do
      assert_text(/Fuel to the flag: standard [\d.]+ L \([\d.]+ L with a lap spare\) · fuel-save [\d.]+ L/)
    end
    assert_text "Fuel to the flag", count: 1
  end

  test "a Driver can't be put on a Stint without a standard Reference Lap" do
    add_driver "Jo"
    visit race_stints_url(@race)

    within "#stint_2" do
      select "Jo", from: "Driver"
    end

    within "#stint_2" do # refused in place, the choice kept until Esc puts back the saved one
      assert_text "Not saved: Driver needs a standard Reference Lap first"
      assert_select "Driver", selected: "Jo"
      find_field("Driver").send_keys(:escape)
      assert_select "Driver", selected: "Unassigned"
    end
    assert_nil @race.stints.find_by(number: 2)
  end

  test "a Driver on a Stint can't remove their last standard Reference Lap" do
    visit race_driver_url(@race, @alex)

    fill_in "Night standard", with: ""
    find_field("Night standard").send_keys(:enter)

    assert_text "Not saved: Alex is on a Stint, so needs at least one standard Reference Lap"
    visit race_driver_url(@race, @alex)
    assert_field "Night standard", with: "1:59.5"
  end
  test "the summary shows expected total laps and each Driver's laps against Fair Share" do
    add_driver "Jo", "1:50.0" # on no Stint: not shown, not in the divisor
    visit race_stints_url(@race)

    total = find("#expected_total_laps").text.to_i
    assert_operator total, :>, 29 * 4 # Alex alone is short of ¼ of the race
    within("#fair_share") do
      assert_text "Alex 29 laps"
      assert_text "not met"
      assert_no_text "Jo"
    end

    within "#stint_1" do
      fill_in "Actual Laps", with: "20\n"
    end

    assert_text "Stint 1: Actual Laps → 20"
    assert_selector "#expected_total_laps", text: (total - 9).to_s
    within("#fair_share") { assert_text "Alex 20 laps" }
  end
end
