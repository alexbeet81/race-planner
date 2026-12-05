require "test_helper"
require "turbo/broadcastable/test_helper"

# Every open page of a Race listens on its token's stream (ADR 0001: nothing else identifies a Race).
class LiveUpdatesTest < ActiveSupport::TestCase
  include Turbo::Broadcastable::TestHelper

  {
    "the Race" => -> { update!(name: "Renamed") },
    "a Driver" => -> { drivers.first.update!(name: "Renamed") },
    "a Reference Lap" => -> { drivers.first.reference_laps.first.update!(lap_time: 119) },
    "a Stint" => -> { stints.first.update!(fuel_mode: "fuel_save") },
    "Availability" => -> { driver_availabilities.first.update!(status: "blocked") },
    "a Time-of-Day Period" => -> { time_of_day_periods.first.update!(factor: 1.02) }
  }.each do |what, change|
    test "changing #{what} refreshes that Race's pages and no other Race's" do
      race = races(:one)

      assert_turbo_stream_broadcasts race.token, count: 1 do
        assert_no_turbo_stream_broadcasts(races(:two).token) { race.instance_exec(&change) }
      end
    end
  end
end
