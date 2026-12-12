require "application_system_test_case"

# Race one: Session Start 07:00, Green Flag 08:00 UTC, Alex (Europe/London) on Stint 1,
# 29 laps of 2:00.707 + 74 s pit: Planned End 08:59:34.5.
class RaceDayTest < ApplicationSystemTestCase
  setup { @race = races(:one) }

  def at(hh_mm_ss) = Time.zone.parse("2026-09-19 #{hh_mm_ss}")

  test "days before the Green Flag: nothing, and no actual columns" do
    travel_to at("08:00:00") - 3.days
    visit race_stints_url(@race)

    assert_selector "#stint_1"
    assert_no_selector "#race_day"
    assert_no_text "On track"
    assert_no_field "Actual End"
    assert_no_field "Actual Laps"
  end

  test "in the last hour: Green Flag countdown and the first Stint's Driver, in the car by Session Start in their Local Time" do
    travel_to at("07:30:00")
    visit race_stints_url(@race)

    within "#race_day" do
      assert_text(/Green Flag in\s+00:(30:00|29:\d\d)/i)
      assert_text(/First Stint\s+1\s*Alex/)
      assert_text "in the car by 08:00 BST · 07:00 UTC"
    end
    assert_no_field "Actual End"
  end

  test "running: On track, Next, the Stint highlighted and the actual columns in the grid" do
    travel_to at("08:30:00")
    visit race_stints_url(@race)

    within "#on_track" do
      assert_text "On track · Stint 1 of"
      assert_text "Alex"
      assert_text(/Started\s+08:00/)
      assert_text(/Planned End\s+08:59/)
      assert_text(/Expected laps\s+29/)
      assert_text(/Ideal In-Lap\s+29/)
      assert_text "No tyres · Standard"
    end
    within("#race_day") { assert_field "Actual Laps", with: "29" }
    within("#next_stint") { assert_text "Next · Stint 2 · 08:59 UTC"; assert_text "Unassigned" }
    within "#stint_1" do
      assert_text "On track"
      assert_field "Actual End"
      assert_field "Actual Laps"
    end
  end

  test "Car rejoined → Confirm records the frozen time; later Stints move and Undo clears it" do
    travel_to at("08:30:00")
    visit race_stints_url(@race)

    within("#race_day") { click_on "One lap fewer" }
    click_on "Car rejoined"
    within("#confirm_stop") do
      assert_text "Actual Laps 28"
      assert_text "In-Lap 28"
    end
    frozen = find("#frozen_time").text
    sleep 1.5 # confirming later still records the moment of the tap
    click_on "Confirm"

    assert_text "Stint 1 recorded at #{frozen}. Later Stints moved for everyone."
    stint = stints(:one).reload
    assert_equal [ frozen, 28, 28 ], [ stint.actual_end_at.strftime("%H:%M:%S"), stint.actual_laps, stint.actual_in_lap ]
    within("#recorded_stops") { assert_text "#1" }

    click_on "Undo"
    assert_no_selector "#recorded_stops"
    assert_equal [ nil, nil, nil ], stints(:one).reload.then { [ it.actual_end_at, it.actual_laps, it.actual_in_lap ] }
  end

  test "Cancel records nothing" do
    travel_to at("08:30:00")
    visit race_stints_url(@race)

    click_on "Car rejoined"
    within("#confirm_stop") { click_on "Cancel" }

    assert_no_selector "#confirm_stop[open]"
    assert_nil stints(:one).reload.actual_end_at
  end

  test "Enter a different time (hh:mm:ss) for a missed stop; Recorded stops show how far off plan it is" do
    travel_to at("09:40:00")
    visit race_stints_url(@race)

    within("#on_track") { assert_text "Stint 1" } # nobody recorded its stop yet
    find("summary", text: "Enter a different time").click
    fill_in "Actual End (UTC, hh:mm:ss)", with: "09:24:34"
    click_on "Car rejoined"
    within("#confirm_stop") { assert_text "09:24:34" }
    click_on "Confirm"

    within("#recorded_stops") do
      assert_text "#1"
      assert_text "29 laps"
      assert_text "09:24:34"
      assert_text "+25 min"
    end
  end
end
