require "test_helper"

class StintsHelperTest < ActionView::TestCase
  include ApplicationHelper
  setup do
    @race = Race.create!(race_settings(race_duration_hours: "2", green_flag_time_of_day: "14:00"))
    morning = @race.time_of_day_periods.find_by!(name: "Morning")
    { "Alex" => "Europe/London", "Jo" => "America/New_York", "Sam" => "Europe/London" }.each do |name, time_zone|
      @race.drivers.create!(name:, time_zone:).reference_laps.create!(time_of_day_period: morning, fuel_mode: "standard", lap_time: "2:00.0")
    end
    @schedule = Schedule.for(@race.reload)
  end

  test "a moment reads in Real Time and Time of Day" do
    assert_equal "08:00 · Time of Day 14:00", strip_tags(stint_clocks(@race, @schedule.stints.first.start_at))
  end

  test "every Stint, assigned or not, shows its times in each Driver's Local Time, one line per time zone" do
    # Unassigned Stint 1: 08:00 to 08:59:14 UTC
    assert_equal [ "Alex, Sam 09:00–09:59 BST", "Jo 04:00–04:59 EDT" ],
                 Nokogiri::HTML.fragment(local_times(@race.drivers, @schedule.stints.first)).css("p").map(&:text)
  end

  test "Local Time ends at the Actual End once it's recorded" do
    @race.stints.create!(number: 1, actual_end_at: Time.zone.parse("2026-09-19 09:10"))
    assert_equal "Alex, Sam 09:00–10:10 BST",
                 Nokogiri::HTML.fragment(local_times(@race.drivers, Schedule.for(@race.reload).stints.first)).css("p").first.text
  end
end
