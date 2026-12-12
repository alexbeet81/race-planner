require "application_system_test_case"

# Race day at a phone's width: the cards stack above the Stint list.
# Race one as in RaceDayTest: Green Flag 08:00 UTC, Alex on Stint 1, 29 laps of 2:00.707.
class PhoneRaceDayTest < ApplicationSystemTestCase
  setup do
    @race = races(:one)
    page.current_window.resize_to(390, 844) # one window: the grid has a single browser slot
  end

  teardown { page.current_window.resize_to(1400, 1400) }

  def at(hh_mm_ss) = Time.zone.parse("2026-09-19 #{hh_mm_ss}")

  test "in the last hour: countdown and first Stint above the list" do
    travel_to at("07:30:00")
    visit race_stints_url(@race)

    within("#race_day") { assert_text(/Race day · Green Flag in.*First Stint: Alex, in the car by/m) }
    assert find("#race_day").rect.y < find("#phone_stint_1").rect.y
  end

  test "running: On track with the lap, Coming up, the jump link, and actual fields only in started Stints' sheets" do
    travel_to at("08:30:00")
    visit race_stints_url(@race)

    within("#on_track") { assert_text "About lap 15 of 29" } # 1800 s ÷ 120.707 s
    within("#next_stint") { assert_text "Stint 2" }
    within "#coming_up" do
      assert_text "#3"
      assert_text "#5"
      assert_no_text "#6"
    end
    assert_link "Jump to the full Schedule ↓", href: "#phone_stints"

    find("#phone_stint_1").click
    within("#sheet_1") do
      assert_field "Actual Laps"
      assert_field "In-Lap"
      assert_field "Actual End"
      click_on "Done"
    end
    find("#phone_stint_2").click
    within("#sheet_2") { assert_no_field "Actual Laps" }
  end

  test "recording from the phone: tap, step laps in the sheet, confirm, undo" do
    travel_to at("08:30:00")
    visit race_stints_url(@race)

    click_on "Car rejoined"
    within "#confirm_stop" do
      click_on "One lap fewer"
      assert_text "Actual Laps 28"
      assert_text "In-Lap 28"
      click_on "Confirm"
    end

    assert_text "Stint 1 recorded at"
    assert_equal 28, stints(:one).reload.actual_laps
    click_on "Undo"
    assert_no_selector "#recorded_stops"
    assert_nil stints(:one).reload.actual_end_at
  end
end
