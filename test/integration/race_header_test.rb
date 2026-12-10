require "test_helper"

# The slim Race header (#53): breadcrumb, name, countdown, save status, plan summary, four tabs and a phone page menu.
# Race one: Green Flag 2026-09-19 08:00 UTC, 24 h.
class RaceHeaderTest < ActionDispatch::IntegrationTest
  setup { @race = races(:one) }

  test "breadcrumb, name, summary figures and the four tabs; no stat tiles" do
    travel_to Time.utc(2026, 9, 16, 4, 30)
    get race_stints_url(@race)

    schedule = Schedule.for(@race)
    assert_select "header" do
      assert_select "a[href='#{races_path}']", "← Races"
      assert_select "h1", "Britcar 24h"
      assert_select "#countdown", "Green Flag in 3d 3h 30m"
      assert_select "#save_status"
      assert_select "#plan_summary", text: /24h · 19 Sep 08:00 UTC/
      assert_select "#plan_summary", text: /#{schedule.stints.size} Stints/
      assert_select "#plan_summary", text: /#{schedule.expected_total_laps} laps/
      assert_select "#plan_summary", text: /Fair Share #{schedule.fair_share.ceil}/
    end
    assert_equal %w[Schedule Availability Drivers Settings], css_select("nav[aria-label='Race pages'] a").map(&:text)
    assert_select "nav[aria-label='Race pages'] a[aria-current=page]", "Schedule"
    assert_select "details#page_menu summary", /Schedule/
    assert_select "details#page_menu a", text: "All Races"
    assert_no_match "Time of Day at Green Flag", response.body
  end

  test "the countdown switches to the Chequered Flag at the Green Flag" do
    travel_to Time.utc(2026, 9, 19, 8)
    get edit_race_url(@race)

    assert_select "#countdown", "Chequered Flag in 1d 0h 0m"
    assert_select "nav[aria-label='Race pages'] a[aria-current=page]", "Settings"
  end

  test "after the Chequered Flag the header says the race is finished" do
    travel_to Time.utc(2026, 9, 21)
    get race_drivers_url(@race)

    assert_select "#countdown", "Finished"
  end
end
