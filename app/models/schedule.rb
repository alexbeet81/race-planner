# The Schedule of a Race, calculated from its settings, Drivers, Reference Laps and each Stint's inputs and
# actuals. Nothing here is stored: pages (and live updates) render Schedule.for(race).
#
# The rule, as the workbook: laps = floor(tank ÷ fuel per lap for the Fuel Mode); duration =
# laps × (Lap Time + Pace Adjustments so far) + pit stop (+ tyre change); the Lap Time is the Driver's (or the
# team average when unassigned) for the Time-of-Day Period the Stint starts in. Each Stint starts at the previous
# one's Actual End, else its Planned End, and Stints are added until one reaches the flag, which cuts it short.
# A Stint whose fuel runs out before the flag but whose pit stop ends after it is also the last, short of fuel.
class Schedule
  PlannedStint = Data.define(:stint, :driver, :start_at, :laps, :lap_time, :planned_end_at, :ideal_in_lap, :last, :laps_short) do
    delegate :number, :fuel_mode, :change_tyres, :pace_adjustment, :actual_end_at, :actual_laps, :actual_in_lap, to: :stint

    def end_at = actual_end_at || planned_end_at
  end

  LastStintFuel = Data.define(:fuel_mode, :litres, :with_margin)

  attr_reader :race, :stints

  def self.for(race) = new(race)

  def initialize(race)
    @race = race
    @drivers = race.drivers.index_by(&:id)
    @periods = race.time_of_day_periods.to_a
    @stints = build_stints
  end

  # Fuel to put in for the last Stint in each Fuel Mode: time to the flag ÷ Lap Time × fuel per lap, and with
  # one lap more. Laps stay fractional, as the workbook's Final Fuel Stint Calculator.
  def last_stint_fuel
    last = stints.last or return []
    period = period_at(last.start_at)
    pace_adjustment = last.lap_time - lap_time(last.driver, period, last.fuel_mode)
    FuelMode::MODES.map do |mode|
      per_lap = race.fuel_per_lap_for(mode)
      laps = (race.chequered_flag_at - last.start_at).to_d / (lap_time(last.driver, period, mode) + pace_adjustment)
      LastStintFuel.new(fuel_mode: mode, litres: (laps * per_lap).round(2), with_margin: ((laps + 1) * per_lap).round(2))
    end
  end

  # Clashes for one planned Stint. They warn, never block.
  def warnings(planned)
    warnings = []
    warnings << "Fuel runs out #{planned.laps_short} #{"lap".pluralize(planned.laps_short)} before the flag: plan a fuel-save Stint or a splash" if planned.laps_short
    driver = planned.driver or return warnings
    warnings << "#{driver.name} isn't open for all of this Stint" unless availability(driver, planned) == "open"
    in_a_row = stints.first(planned.number).reverse.take_while { it.driver == driver }.size
    if driver.max_stints_in_a_row && in_a_row > driver.max_stints_in_a_row
      warnings << "#{driver.name} is on #{in_a_row} Stints in a row (most #{driver.max_stints_in_a_row})"
    end
    warnings
  end

  # Actual Laps for finished Stints, expected laps for the rest.
  def expected_total_laps = stints.sum { stint_laps(it) }

  # iRacing's minimum laps per Driver: ¼ of the expected total laps ÷ the Drivers on at least one Stint.
  def fair_share
    Rational(expected_total_laps, 4 * driver_laps.size) if driver_laps.any?
  end

  # Each Driver on a Stint and their laps (actual + expected).
  def driver_laps
    @driver_laps ||= stints.select(&:driver).group_by(&:driver).transform_values { it.sum { stint_laps(it) } }
  end

  # The Stint on track: the first one started by then with no Actual End yet. Until its stop is recorded it
  # stays on track, even past its Planned End, so "Car rejoined" records the right Stint when the car is late.
  def on_track(at = Time.current) = stints.find { !it.actual_end_at && it.start_at <= at }

  def recorded_stops = stints.select(&:actual_end_at)

  # The Time-of-Day Period a moment falls in.
  def period_at(at)
    seconds = race.time_of_day(at).seconds_since_midnight
    @periods.reverse.find { it.start_time_of_day.seconds_since_midnight <= seconds } || @periods.last
  end

  # A Driver's Availability over a Stint, from every slot it touches up to the flag (slots past the flag aren't on
  # the lanes, so nobody could set them): "blocked" if any slot is, else "tentative", else "not set", else "open".
  def availability(driver, planned)
    @availability ||= DriverAvailability.by_slot(race.driver_availabilities)
    statuses = DriverAvailability.slots(planned.start_at, [ planned.end_at, race.chequered_flag_at ].min)
                                 .map { @availability[[ driver.id, it.to_i ]]&.status || "not set" }
    [ "blocked", "tentative", "not set" ].find { statuses.include?(it) } || "open"
  end

  private

  def stint_laps(planned) = planned.actual_laps || planned.laps

  def build_stints
    saved = race.stints.index_by(&:number)
    start = race.green_flag_at
    in_lap = 0
    pace_adjustment = 0
    planned = []

    while start < race.chequered_flag_at
      stint = saved[planned.size + 1] || Stint.new(race:, number: planned.size + 1)
      driver = @drivers[stint.driver_id]
      pace_adjustment += stint.pace_adjustment || 0
      base = lap_time(driver, period_at(start), stint.fuel_mode)
      return [] unless base # nobody has a Reference Lap yet

      lap = base + pace_adjustment
      laps = (race.fuel_tank / race.fuel_per_lap_for(stint.fuel_mode)).floor
      laps_to_flag = ((race.chequered_flag_at - start) / lap).ceil
      laps_short = nil
      if laps >= laps_to_flag
        last = true
        laps = laps_to_flag
        planned_end = start + laps * lap
      else
        planned_end = start + laps * lap + race.pit_stop_time + ((stint.change_tyres && race.tyre_change_time) || 0)
        last = (stint.actual_end_at || planned_end) >= race.chequered_flag_at # the pit stop runs past the flag
        laps_short = laps_to_flag - laps if last
      end
      in_lap += stint.actual_laps || laps

      planned << PlannedStint.new(stint:, driver:, start_at: start, laps:, lap_time: lap, planned_end_at: planned_end, ideal_in_lap: in_lap, last:, laps_short:)
      in_lap = stint.actual_in_lap || in_lap
      start = stint.actual_end_at || planned_end
    end
    planned
  end

  # The Driver's Lap Time, or for an unassigned Stint the average of every Driver who has one.
  def lap_time(driver, period, fuel_mode)
    return driver.lap_time(period, fuel_mode)&.seconds if driver

    times = @drivers.values.filter_map { it.lap_time(period, fuel_mode)&.seconds }
    (times.sum / times.size).round(3) if times.any?
  end
end
