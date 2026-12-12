require "test_helper"

# Default periods: Morning 04:00 1.00, Afternoon 11:00 1.01, Evening 18:00 0.99, Night 21:00 0.99.
# Green Flag 08:00 real time and Time of Day, so the two clocks match until midnight.
class ScheduleTest < ActiveSupport::TestCase
  setup do
    @race = Race.create!(race_settings(fuel_save_fuel_per_lap: "3.61"))
    @morning = @race.time_of_day_periods.find_by!(name: "Morning")
  end

  def driver(name, morning_lap)
    @race.drivers.create!(name:).tap { it.reference_laps.create!(time_of_day_period: @morning, fuel_mode: "standard", lap_time: morning_lap) }
  end

  def stint(number, **attributes) = @race.stints.create!(number:, **attributes)

  def schedule = Schedule.for(@race.reload)

  def at(hh_mm_ss) = Time.zone.parse("2026-09-19 #{hh_mm_ss}")

  # A hand-worked example of the workbook's rules, including fuel-save and an unassigned Stint: 4 drivers, 24h, 108.9 L tank,
  # 3.71 / 3.61 L per lap, 74 s pit stop.
  test "the workbook's rules, worked by hand" do
    drivers = { "A" => "2:00.0", "B" => "2:01.0", "C" => "1:59.0", "D" => "2:02.0" }.map { |name, lap| driver(name, lap) }
    stint 1, driver: drivers[0]
    stint 2, driver: drivers[1]
    stint 3, driver: drivers[2]
    stint 4, driver: drivers[3], fuel_mode: "fuel_save"

    rows = schedule.stints.first(5).map { [ it.number, it.driver&.name, it.start_at, it.laps, it.lap_time, it.planned_end_at, it.ideal_in_lap ] }

    assert_equal [
      # 108.9 ÷ 3.71 = 29 laps; 29 × 120 + 74 = 3554 s
      [ 1, "A", at("08:00:00"), 29, 120, at("08:59:14"), 29 ],
      [ 2, "B", at("08:59:14"), 29, 121, at("09:58:57"), 58 ],
      [ 3, "C", at("09:58:57"), 29, 119, at("10:57:42"), 87 ],
      # Fuel-save, started in the Morning: 108.9 ÷ 3.61 = 30 laps of 122 × 1.006 = 122.732; 3681.96 + 74 s
      [ 4, "D", at("10:57:42"), 30, BigDecimal("122.732"), at("12:00:17.96"), 117 ],
      # Unassigned, started in the Afternoon: team average of 121.2, 122.21, 120.19, 123.22
      [ 5, nil, at("12:00:17.96"), 29, BigDecimal("121.705"), at("13:00:21.405"), 146 ]
    ], rows
  end

  # The team's workbook ("Britcar 24hrs - 8am start 19_9_26.xlsx", Schedule rows 5–9). Stops before 21:00
  # Time of Day: the workbook's period lookup misses Night (0.99) and uses 1.00 there.
  test "the workbook's Schedule" do
    @race.update!(session_start_time: "08:00", green_flag_time: "08:45", green_flag_time_of_day: "16:30",
                  fuel_save_factor: BigDecimal("121") / BigDecimal("120.25"))
    driver("Alex", "2:00.0")
    driver("Ted", "2:00.0")
    stephen = driver("Stephen", "2:00.0")
    stewart = driver("Stewart", "2:01.0")
    stint 1, driver: stewart, actual_end_at: at("09:44:00"), actual_in_lap: 29
    stint 2, driver: stewart
    stint 3, driver: stewart
    stint 4, driver: stephen, fuel_mode: "fuel_save"
    stint 5, driver: stephen, fuel_mode: "fuel_save"

    rows = schedule.stints.first(5).map { [ it.start_at, it.laps, it.planned_end_at.round, it.ideal_in_lap ] }

    # Workbook columns: GMT Start, Calc Laps, GMT End (to the second, as the sheet shows it), Ideal In-Lap
    assert_equal [
      [ at("08:45:00"), 29, at("09:45:18"), 29 ],
      [ at("09:44:00"), 29, at("10:44:18"), 58 ],
      [ at("10:44:18.09"), 29, at("11:43:26"), 87 ],
      [ at("11:43:26"), 30, at("12:44:26"), 117 ],
      [ at("12:44:26.23"), 30, at("13:45:26"), 147 ]
    ], rows
  end

  def two_hour_race
    @race.update!(race_duration_hours: "2")
    driver("A", "2:00.0")
  end

  def ends = schedule.stints.map { [ it.number, it.start_at, it.laps, it.planned_end_at, it.last ] }

  test "Stints fill the race and the last one is cut short at the flag, with no pit stop" do
    two_hour_race
    assert_equal [
      [ 1, at("08:00:00"), 29, at("08:59:14"), false ],
      [ 2, at("08:59:14"), 29, at("09:58:28"), false ],
      # 92 s left at the flag: the lap in progress is finished
      [ 3, at("09:58:28"), 1, at("10:00:28"), true ]
    ], ends
  end

  test "an Actual End moves every later Stint; Stints past the flag disappear and new ones appear" do
    two_hour_race
    stint 1, actual_end_at: at("09:00:00"), actual_in_lap: 28
    assert_equal [ 2, at("09:00:00"), 29, at("09:59:14"), false ], ends[1]
    assert_equal [ 3, at("09:59:14"), 1, at("10:01:14"), true ], ends[2]
    # Later ideal In-Laps count on from the actual In-Lap
    assert_equal [ 29, 57, 58 ], schedule.stints.map(&:ideal_in_lap)

    stint 2, actual_end_at: at("10:00:30")
    assert_equal 2, schedule.stints.size

    @race.stints.find_by!(number: 2).update!(actual_end_at: nil)
    @race.stints.find_by!(number: 1).update!(actual_end_at: at("08:00:30"))
    assert_equal [ 4, at("09:58:58"), 1, at("10:00:58"), true ], ends.last
  end

  test "the Stint on track is the first started one without an Actual End; recorded stops have one" do
    two_hour_race
    assert_nil schedule.on_track(at("07:59:59"))
    assert_equal 1, schedule.on_track(at("08:30:00")).number
    assert_equal 1, schedule.on_track(at("09:30:00")).number # the car is late: still on track until recorded

    stint 1, actual_end_at: at("08:50:00")
    assert_equal 2, schedule.on_track(at("08:55:00")).number
    assert_equal [ 1 ], schedule.recorded_stops.map(&:number)
  end

  test "a Stint whose fuel runs out before the flag but whose pit stop ends after it is the last, with a warning" do
    two_hour_race
    stint 1, actual_end_at: at("09:01:00")
    # Stint 2's 29 laps end at 09:59:00, 60 s before the flag; the 74 s pit stop ends after it
    assert_equal [ 2, at("09:01:00"), 29, at("10:00:14"), true ], ends.last
    assert_equal 1, schedule.stints.last.laps_short
    assert_equal [ "Fuel runs out 1 lap before the flag: plan a fuel-save Stint or a splash" ], warnings.last
    assert_equal %w[standard fuel_save], schedule.last_stint_fuel.map(&:fuel_mode)
  end

  test "the running ideal In-Lap counts recorded Actual Laps" do
    two_hour_race
    stint 1, actual_laps: 27
    assert_equal [ 27, 56, 57 ], schedule.stints.map(&:ideal_in_lap)
  end

  test "a Pace Adjustment slows its Stint and every later one; tyres add their change time" do
    two_hour_race
    @race.update!(tyre_change_time_seconds: "20")
    stint 2, pace_adjustment: 1, change_tyres: true
    stint 3, pace_adjustment: 0.5

    assert_equal [ 120, 121, BigDecimal("121.5") ], schedule.stints.map(&:lap_time)
    # 29 × 121 + 74 + 20 = 3603 s
    assert_equal at("09:59:17"), schedule.stints[1].planned_end_at
  end

  test "Time of Day runs from its setting at the Green Flag and picks the period a Stint starts in" do
    @race.update!(green_flag_time_of_day: "10:30")
    driver("A", "2:00.0")
    schedule = self.schedule

    assert_equal "11:29", @race.time_of_day(at("08:59:14")).strftime("%H:%M")
    # Stint 2 starts at 11:29 Time of Day: Afternoon, 1.01
    assert_equal [ 120, BigDecimal("121.2") ], schedule.stints.first(2).map(&:lap_time)
  end

  test "fuel for the last Stint: time to the flag ÷ Lap Time × fuel per lap in each Fuel Mode, and with one more lap as a margin" do
    two_hour_race
    stint 1, actual_end_at: at("08:30:00")
    # Last Stint starts 09:29:14 with 1846 s to the flag: 15.383 laps of 120 s, or 15.292 of 120.72 s fuel-save
    assert_equal({ "standard" => [ BigDecimal("57.07"), BigDecimal("60.78") ],
                   "fuel_save" => [ BigDecimal("55.2"), BigDecimal("58.81") ] },
                 schedule.last_stint_fuel.to_h { [ it.fuel_mode, [ it.litres, it.with_margin ] ] })
  end

  def available(driver, status, *hh_mms)
    hh_mms.each { @race.driver_availabilities.create!(driver:, status:, window_start_at: at(it), window_end_at: at(it) + 30.minutes) }
  end

  def warnings = schedule.stints.map { schedule.warnings(it) }

  test "a Stint warns when its Driver isn't open for every slot it touches, including the slot it ends in" do
    two_hour_race
    a = @race.drivers.first
    stint 1, driver: a
    # Stint 1 runs 08:00 to 08:59:14, so it touches the 08:30 slot right up to its end
    available a, :open, "08:00"
    available a, :tentative, "08:30"
    assert_equal [ "A isn't open for all of this Stint" ], warnings.first

    @race.driver_availabilities.find_by!(window_start_at: at("08:30")).open!
    assert_empty warnings.first
    # Unassigned Stints and unanswered slots for nobody: no warning
    assert_empty warnings.last
  end

  test "a Stint ending exactly on a slot boundary doesn't touch the next slot" do
    two_hour_race
    a = @race.drivers.first
    stint 1, driver: a, actual_end_at: at("09:00:00")
    available a, :open, "08:00", "08:30"
    available a, :blocked, "09:00"
    assert_empty warnings.first
  end

  test "the last Stint's laps past the flag don't need Availability: the grid stops at the flag" do
    two_hour_race
    a = @race.drivers.first
    (1..3).each { stint it, driver: a }
    # The last Stint ends at 10:00:28, in the 10:00 slot, which isn't on the grid
    available a, :open, *%w[08:00 08:30 09:00 09:30]
    assert_equal [ [], [], [] ], warnings
  end

  test "a Driver's Availability over a Stint is its worst slot: blocked, then tentative, then not set, else open" do
    two_hour_race
    a = @race.drivers.first
    availability = -> { schedule.then { it.availability(a, it.stints.first) } } # Stint 1 touches 08:00 and 08:30
    assert_equal "not set", availability.()
    available a, :tentative, "08:00"
    assert_equal "tentative", availability.()
    available a, :blocked, "08:30"
    assert_equal "blocked", availability.()
    @race.driver_availabilities.update_all(status: :open)
    assert_equal "open", availability.()
  end

  test "a missing entry is not open" do
    two_hour_race
    stint 1, driver: @race.drivers.first
    assert_equal [ "A isn't open for all of this Stint" ], warnings.first
  end

  test "a Stint warns when its Driver goes past their most Stints in a row" do
    @race.update!(race_duration_hours: "5")
    a = driver("A", "2:00.0")
    b = driver("B", "2:00.0")
    a.update!(max_stints_in_a_row: 2)
    available a, :open, *%w[08:00 08:30 09:00 09:30 10:00 10:30 11:00 11:30 12:00 12:30]
    available b, :open, *%w[08:00 08:30 09:00 09:30 10:00 10:30 11:00 11:30 12:00 12:30]
    [ a, a, a, b, a ].each.with_index(1) { |d, n| stint n, driver: d }

    assert_equal [ [], [], [ "A is on 3 Stints in a row (most 2)" ], [], [], [] ], warnings
  end

  # Two-hour race, all Morning at 2:00.0: Stints of 29, 29 and 1 laps.
  test "expected total laps count Actual Laps for finished Stints and expected laps for the rest" do
    two_hour_race
    assert_equal 59, schedule.expected_total_laps

    stint 1, actual_laps: 27
    assert_equal 57, schedule.expected_total_laps
  end

  test "Fair Share is a quarter of the expected total laps over the Drivers on a Stint" do
    a = two_hour_race
    b = driver("B", "2:00.0")
    driver("C", "2:00.0") # on no Stint: not in the divisor
    stint 1, driver: a, actual_laps: 27
    stint 2, driver: b
    stint 3, driver: a

    schedule = self.schedule
    # 57 ÷ 4 ÷ 2 = 7.125
    assert_equal Rational(57, 8), schedule.fair_share
    assert_equal({ a => 28, b => 29 }, schedule.driver_laps)
  end

  test "a Driver is below Fair Share under it in whole laps" do
    a = two_hour_race
    b = driver("B", "2:00.0")
    stint 1, driver: a, actual_laps: 3
    stint 2, driver: b

    schedule = self.schedule
    assert_equal schedule.fair_share.ceil, schedule.fair_share_laps
    assert schedule.below_fair_share?(a)
    assert_not schedule.below_fair_share?(b)
    assert_equal 100, schedule.fair_share_percent(b)
    assert_equal (3 * 100 / schedule.fair_share).to_f.round, schedule.fair_share_percent(a)
  end

  test "with no Driver on a Stint there is no Fair Share" do
    two_hour_race
    assert_nil schedule.fair_share
    assert_empty schedule.driver_laps
  end

  test "with no Reference Laps there is no schedule" do
    assert_empty schedule.stints
    assert_empty schedule.last_stint_fuel
  end
end
