require "test_helper"

# The slim Race header (#53): breadcrumb, name, countdown, save status, Schedule summary, Share Link, tabs and phone menu.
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
      assert_select "#countdown", "Green Flag in 3d 03:30"
      assert_select "#save_status", "All changes saved"
      assert_select "dl#schedule_summary" do
        assert_equal [ "Race", "Stints", "Planned laps", "Fair Share" ], css_select("dt").map(&:text)
        assert_equal [ "24 h · Sat 08:00 UTC", schedule.stints.size.to_s, schedule.expected_total_laps.to_s,
                       "#{schedule.fair_share.ceil} laps" ], css_select("dd").map(&:text)
      end
    end
    assert_equal %w[Schedule Availability Drivers Settings], css_select("nav[aria-label='Race pages'] a").map(&:text)
    assert_select "nav[aria-label='Race pages'] a[aria-current=page]", "Schedule"
    assert_select "button[popovertarget=page_menu]", /Schedule/
    assert_select "#page_menu nav[aria-label=Race] a[aria-current=page]", /Schedule\s+Every Stint, in order/
    assert_select "#page_menu a", text: "← All Races"
    assert_select "#page_menu", text: /Who are you\?/
    assert_no_match "Time of Day at Green Flag", response.body
  end

  test "the countdown switches to the Chequered Flag at the Green Flag" do
    travel_to Time.utc(2026, 9, 19, 8)
    get edit_race_url(@race)

    assert_select "#countdown", "Chequered Flag in 1d 00:00"
    assert_select "nav[aria-label='Race pages'] a[aria-current=page]", "Settings"
  end

  test "after the Chequered Flag the header says the race is finished" do
    travel_to Time.utc(2026, 9, 21)
    get race_drivers_url(@race)

    assert_select "#countdown", "Finished"
  end

  test "the Share Link panel holds the Schedule URL and the access warning on the Schedule and Availability pages" do
    [ race_stints_url(@race), race_driver_availabilities_url(@race) ].each do |page|
      get page

      assert_select "header details#share_link_panel" do
        assert_select "summary", "Share Link"
        assert_select "label[for=header_share_link]", "Share Link"
        assert_select "input#header_share_link[readonly][value=?]", race_stints_url(@race)
        assert_select "p", "Anyone with it can see and edit the Race."
        assert_select "button[data-action='copy#copy']", "Copy"
      end
    end
  end
end
