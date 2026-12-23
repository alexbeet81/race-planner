require "test_helper"

class RaceTest < ActiveSupport::TestCase
  def build_race(**overrides) = Race.new(race_settings(**overrides))

  test "new races get the workbook's Time-of-Day Periods (one Night across midnight) and fuel-save factor" do
    race = build_race
    race.save!

    periods = race.time_of_day_periods.reload.map { [ it.name, it.start_time_of_day.strftime("%H:%M"), it.factor.to_f ] }
    assert_equal [ [ "Morning", "04:00", 1.0 ], [ "Afternoon", "11:00", 1.01 ], [ "Evening", "18:00", 0.99 ], [ "Night", "21:00", 0.99 ] ], periods
    assert_equal 1.006, race.reload.fuel_save_factor.to_f
    assert_equal "0.6", race.fuel_save_percent_slower
  end

  test "durations are typed in parts: hours and minutes, or minutes and seconds" do
    race = build_race(race_duration_hours: "2", race_duration_minutes: "40",
                      pit_stop_time_minutes: "2", pit_stop_time_seconds: "5.5",
                      tyre_change_time_minutes: "", tyre_change_time_seconds: "25")
    race.save!
    race = Race.find(race.id)

    assert_equal 160.minutes.to_i, race.race_duration.to_i
    assert_equal 125.5, race.pit_stop_time.to_f
    assert_equal 25, race.tyre_change_time.to_i
    assert_equal [ 2, 40, 2, 5.5 ], [ race.race_duration_hours, race.race_duration_minutes, race.pit_stop_time_minutes, race.pit_stop_time_seconds ]
  end

  test "a bare number of hours is a whole race length, not seconds" do
    race = build_race(race_duration_hours: "24", race_duration_minutes: "")
    assert_equal 24.hours.to_i, race.race_duration.to_i
  end

  test "real times are typed as a date plus 24-hour time, and stored in UTC" do
    race = build_race(green_flag_date: "2026-09-19", green_flag_time: "8:05")
    race.save!

    utc = Race.connection.select_value("SELECT green_flag_at FROM races WHERE id = #{race.id}")
    assert_equal "2026-09-19 08:05:00", utc.to_s.first(19)
    assert_equal [ "2026-09-19", "08:05" ], [ Race.find(race.id).green_flag_date, Race.find(race.id).green_flag_time ]
  end

  test "times not typed as HH:MM are refused" do
    race = build_race(green_flag_time: "8pm", green_flag_time_of_day: "25:00")
    assert_not race.valid?
    assert_includes race.errors[:green_flag_at], "time must be typed as HH:MM, e.g. 08:00"
    assert_includes race.errors[:green_flag_time_of_day], "must be typed as HH:MM, e.g. 08:00"
  end

  test "missing settings are rejected" do
    race = Race.new
    assert_not race.valid?
    %i[session_start green_flag_at race_duration green_flag_time_of_day fuel_tank fuel_per_lap pit_stop_time].each do |attribute|
      assert_includes race.errors[attribute], "can't be blank"
    end
  end

  test "impossible settings are rejected" do
    {
      { fuel_tank: "0" } => [ :fuel_tank, "must be greater than 0" ],
      { green_flag_time: "06:59" } => [ :green_flag_at, "can't be before Session Start" ],
      { fuel_per_lap: "120" } => [ :fuel_per_lap, "can't be more than the tank" ],
      { fuel_save_fuel_per_lap: "120" } => [ :fuel_save_fuel_per_lap, "can't be more than the tank" ],
      { race_duration_hours: "0", race_duration_minutes: "0" } => [ :race_duration, "must be longer than zero" ],
      { pit_stop_time_minutes: "0", pit_stop_time_seconds: "0" } => [ :pit_stop_time, "must be longer than zero" ],
      { fuel_save_percent_slower: "-100" } => [ :fuel_save_factor, "must be greater than 0" ]
    }.each do |settings, (attribute, message)|
      race = build_race(**settings)
      assert_not race.valid?, "#{settings} should be invalid"
      assert_includes race.errors[attribute], message
    end
  end

  test "the fuel-save factor is edited as a percentage" do
    race = build_race(fuel_save_percent_slower: "1.5")
    assert_equal BigDecimal("1.015"), race.fuel_save_factor
  end

  test "name is optional" do
    race = build_race(name: "")
    assert race.valid?
    assert_equal "Untitled Race", race.display_name
  end

  test "the token is encrypted in the database, and still finds its Race" do
    race = races(:one)
    copy = race.copy(name: "Britcar 24h (2027)", start_date: "2027-03-06")

    [ race, copy, build_race.tap(&:save!) ].each do |saved|
      stored = Race.connection.select_value("SELECT token FROM races WHERE id = #{saved.id}")
      assert_not_includes stored, saved.token
      assert_equal saved, Race.find_by(token: saved.token)
    end
  end

  test "copying a Race keeps its setup and the team's Stint choices, moved to the new start date, without actuals or Availability" do
    race = races(:one)
    race.update!(tyre_change_time: 25.seconds, fuel_save_factor: 1.01, password: "k7mqx4tp")
    race.stints.find_by!(number: 1).update!(fuel_mode: "fuel_save", change_tyres: true, pace_adjustment: 0.5,
                                            actual_end_at: Time.utc(2026, 9, 19, 9), actual_laps: 29, actual_in_lap: 29)
    race.stints.create!(number: 3, change_tyres: true)
    reference_laps(:night).update!(starting_guess: true)

    copy = race.copy(name: "Britcar 24h (2027)", start_date: "2027-03-06")

    assert copy.persisted?
    assert_not_equal race.token, copy.token
    assert_nil copy.password # a new Race starts unprotected
    assert_equal "Britcar 24h (2027)", copy.name
    assert_equal Time.utc(2027, 3, 6, 7), copy.session_start
    assert_equal Time.utc(2027, 3, 6, 8), copy.green_flag_at
    assert_equal [ 24.hours.to_i, 74, 25, "08:00", 108.9, 3.71, 3.61, 1.01 ],
                 [ copy.race_duration.to_i, copy.pit_stop_time.to_i, copy.tyre_change_time.to_i, copy.green_flag_time_of_day.strftime("%H:%M"),
                   copy.fuel_tank.to_f, copy.fuel_per_lap.to_f, copy.fuel_save_fuel_per_lap.to_f, copy.fuel_save_factor.to_f ]
    assert_equal [ [ "Morning", "04:00", 1.0 ], [ "Night", "21:00", 0.99 ] ],
                 copy.time_of_day_periods.map { [ it.name, it.start_time_of_day.strftime("%H:%M"), it.factor.to_f ] }

    driver = copy.drivers.sole
    assert_equal [ "Alex", "Europe/London", "#f472b6", 2 ], [ driver.name, driver.time_zone, driver.colour, driver.max_stints_in_a_row ]
    assert_equal [ [ "Night", "standard", 119.5, true ] ], driver.reference_laps.map { [ it.time_of_day_period.name, it.fuel_mode, it.lap_time.to_f, it.starting_guess ] }
    assert_equal copy, driver.reference_laps.sole.time_of_day_period.race

    stints = copy.stints.order(:number).map { [ it.number, it.driver, it.fuel_mode, it.change_tyres, it.pace_adjustment&.to_f, it.actual_end_at, it.actual_laps, it.actual_in_lap ] }
    assert_equal [ [ 1, driver, "fuel_save", true, 0.5, nil, nil, nil ], [ 3, nil, "standard", true, nil, nil, nil, nil ] ], stints
    assert_empty copy.driver_availabilities

    copy.drivers.sole.update!(name: "Changed")
    copy.update!(fuel_tank: 100)
    assert_equal [ "Alex", 108.9 ], [ race.drivers.sole.reload.name, race.reload.fuel_tank.to_f ]
  end

  test "a copy needs a start date" do
    copy = races(:one).copy(name: "Next", start_date: "")
    assert_not copy.persisted?
    assert_includes copy.errors[:session_start], "can't be blank"
  end

  test "a copy that can't be completed keeps nothing and says why" do
    race = races(:one)
    drivers(:one).update_column(:colour, "red") # saved before colours were checked

    copy = nil
    assert_no_difference([ "Race.count", "Driver.count" ]) { copy = race.copy(name: "Next", start_date: "2027-03-06") }
    assert_not copy.persisted?
    assert_equal [ "Driver Colour must be a colour like #f59e0b" ], copy.errors.full_messages
  end
end
