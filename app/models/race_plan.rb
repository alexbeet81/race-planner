# The whole plan for a Race, calculated from its settings, Drivers, Reference Laps and each Stint's inputs and
# actuals. Nothing here is stored: pages (and live updates) render RacePlan.for(race).
#
# Schedule rule, as the workbook: laps = floor(tank ÷ fuel per lap for the Fuel Mode); duration =
# laps × (Lap Time + Pace Adjustments so far) + pit stop (+ tyre change); the Lap Time is the Driver's (or the
# team average when unassigned) for the Time-of-Day Period the Stint starts in. Each Stint starts at the previous
# one's Actual End, else its Planned End, and Stints are added until one reaches the flag, which cuts it short.
class RacePlan
  PlannedStint = Data.define(:stint, :driver, :start_at, :laps, :lap_time, :planned_end_at, :ideal_in_lap, :last) do
    delegate :number, :fuel_mode, :change_tyres, :pace_adjustment, :actual_end_at, :actual_laps, :actual_in_lap, to: :stint
  end

  LastStintFuel = Data.define(:fuel_mode, :litres, :with_margin)

  attr_reader :race, :stints

  def self.for(race) = new(race)

  def initialize(race)
    @race = race
    @drivers = race.drivers.index_by(&:id)
    @periods = race.time_of_day_periods.to_a
    @stints = schedule
  end

  def finish_at = race.green_flag_at + race.race_duration

  # The in-sim clock at a Real Time; only its time of day (HH:MM) means anything.
  def time_of_day(at) = race.green_flag_time_of_day + (at - race.green_flag_at)

  # Fuel to put in for the last Stint in each Fuel Mode: time to the flag ÷ Lap Time × fuel per lap, and with
  # one lap more. Laps stay fractional, as the workbook's Final Fuel Stint Calculator.
  def last_stint_fuel
    last = stints.last or return []
    period = period_at(last.start_at)
    pace = last.lap_time - lap_time(last.driver, period, last.fuel_mode)
    Stint.fuel_modes.keys.map do |mode|
      per_lap = fuel_per_lap(mode)
      laps = (finish_at - last.start_at).to_d / (lap_time(last.driver, period, mode) + pace)
      LastStintFuel.new(fuel_mode: mode, litres: (laps * per_lap).round(2), with_margin: ((laps + 1) * per_lap).round(2))
    end
  end

  # Clashes for one planned Stint. They warn, never block.
  def warnings(planned)
    driver = planned.driver or return []
    warnings = []
    warnings << "#{driver.name} isn't open for all of this Stint" unless open_throughout?(driver, planned.start_at, planned.actual_end_at || planned.planned_end_at)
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

  private

  # Every Availability slot the Stint touches must be open (a missing entry isn't).
  def open_throughout?(driver, from, to)
    @availability ||= DriverAvailability.by_slot(race.driver_availabilities)
    slot = DriverAvailability.slot_start(from)
    while slot < to
      return false unless @availability[[ driver.id, slot.to_i ]]&.open?
      slot += DriverAvailability::SLOT
    end
    true
  end

  def stint_laps(planned) = planned.actual_laps || planned.laps

  def schedule
    saved = race.stints.index_by(&:number)
    start = race.green_flag_at
    in_lap = 0
    pace = 0
    planned = []

    while start < finish_at
      stint = saved[planned.size + 1] || Stint.new(race:, number: planned.size + 1)
      driver = @drivers[stint.driver_id]
      pace += stint.pace_adjustment || 0
      base = lap_time(driver, period_at(start), stint.fuel_mode)
      return [] unless base # nobody has a Reference Lap yet

      lap = base + pace
      laps = (race.fuel_tank / fuel_per_lap(stint.fuel_mode)).floor
      last = start + laps * lap >= finish_at
      if last
        laps = ((finish_at - start) / lap).ceil
        planned_end = start + laps * lap
      else
        planned_end = start + laps * lap + race.pit_stop_time + ((stint.change_tyres && race.tyre_change_time) || 0)
      end
      in_lap += stint.actual_laps || laps

      planned << PlannedStint.new(stint:, driver:, start_at: start, laps:, lap_time: lap, planned_end_at: planned_end, ideal_in_lap: in_lap, last:)
      in_lap = stint.actual_in_lap || in_lap
      start = stint.actual_end_at || planned_end
    end
    planned
  end

  def period_at(at)
    seconds = time_of_day(at).seconds_since_midnight
    @periods.reverse.find { it.start_time_of_day.seconds_since_midnight <= seconds } || @periods.last
  end

  # The Driver's Lap Time, or for an unassigned Stint the average of every Driver who has one.
  def lap_time(driver, period, fuel_mode)
    return driver.lap_time(period, fuel_mode)&.seconds if driver

    times = @drivers.values.filter_map { it.lap_time(period, fuel_mode)&.seconds }
    (times.sum / times.size).round(3) if times.any?
  end

  def fuel_per_lap(fuel_mode)
    fuel_mode == "fuel_save" ? race.fuel_save_fuel_per_lap || race.fuel_per_lap : race.fuel_per_lap
  end
end
