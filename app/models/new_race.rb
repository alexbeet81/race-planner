# The New Race wizard's answers, turned into a Race with a complete Schedule: timing from a Preset's Time Slot
# (or typed in for a custom race), a Car Class's figures (as edited), Drivers each with a standard Reference Lap
# in the Green Flag's period, and Stints rotating through the Drivers in the order listed, N per turn, to the flag.
# Availability is ignored. The Race keeps its own copy of everything; nothing points back at the Preset.
class NewRace
  # drivers: [{ name:, time_zone:, typical_lap: "m:ss.s" or blank for the Car Class lap }].
  # Custom timing (no preset): session_start, green_flag_at ("2027-02-06 12:30", UTC), hours, time_of_day ("HH:MM").
  # fuel_tank, fuel_per_lap, pit_stop_seconds and typical_lap, when given, replace the Car Class's figures.
  def initialize(drivers:, stints_per_turn:, car_class:, preset: nil, slot: nil, name: nil,
                 session_start: nil, green_flag_at: nil, hours: nil, time_of_day: nil, **figures)
    @preset = Preset.find(preset) if preset.present?
    @slot = @preset&.slots&.[](slot.to_i)
    @custom = { name:, session_start:, green_flag_at:, hours:, time_of_day: }
    @car_class = (@preset ? @preset.car_classes : Preset.car_classes).find { it.name == car_class.to_s }
    @figures = figures.slice(:fuel_tank, :fuel_per_lap, :pit_stop_seconds, :typical_lap).compact_blank
    @drivers = drivers
    @stints_per_turn = stints_per_turn.to_i
  end

  # Why the last schedule couldn't be built, as a sentence.
  attr_reader :error

  # Saves everything or nothing. Returns the Race: persisted, or new with errors saying why.
  def save
    race = build_race
    Race.transaction { add_drivers_and_stints(race) }
    race
  rescue ActiveRecord::RecordInvalid => invalid
    race.errors.add(:base, describe(invalid.record)) unless invalid.record == race
    race
  end

  # The Schedule the Review step shows: built exactly as save would, then rolled back. Nil if the answers are invalid.
  def schedule
    schedule = nil
    Race.transaction do
      schedule = Schedule.for(add_drivers_and_stints(build_race)) # works its Stints out up front, so it outlives the rollback
      raise ActiveRecord::Rollback
    end
    schedule
  rescue ActiveRecord::RecordInvalid => invalid
    @error = invalid.record.is_a?(Race) ? invalid.record.errors.full_messages.to_sentence : describe(invalid.record)
    nil
  end

  private

  def describe(record)
    who = record.try(:name).presence || record.try(:driver)&.name || record.model_name.human # a Reference Lap names its Driver
    "#{who}: #{record.errors.full_messages.to_sentence}"
  end

  def build_race
    race = Race.new(name: @preset&.name || @custom[:name], **timing, **figures)
    @preset&.periods&.each { race.time_of_day_periods.build(name: it[:name], start_time_of_day: it[:start], factor: it[:factor]) }
    race
  end

  def timing
    return { session_start: @slot.session_start, green_flag_at: @slot.green_flag_at, race_duration: @preset.hours.hours, green_flag_time_of_day: @slot.time_of_day } if @slot

    utc = ActiveSupport::TimeZone["UTC"]
    { session_start: utc.parse(@custom[:session_start].to_s), green_flag_at: utc.parse(@custom[:green_flag_at].to_s),
      race_duration: (@custom[:hours].to_d.hours if @custom[:hours].present?), green_flag_time_of_day: @custom[:time_of_day] }
  end

  def figures
    base = @car_class&.to_h || {}
    figures = base.merge(@figures)
    { fuel_tank: figures[:fuel_tank], fuel_per_lap: figures[:fuel_per_lap], pit_stop_time: (figures[:pit_stop_seconds].to_d.seconds if figures[:pit_stop_seconds].present?) }
  end

  def typical_lap = @figures[:typical_lap] || @car_class&.typical_lap

  def add_drivers_and_stints(race)
    race.errors.add(:base, "Add at least one Driver") if @drivers.empty?
    race.errors.add(:base, "Pick 1, 2 or 3 Stints per turn") unless @stints_per_turn.in?(1..3)
    race.errors.add(:base, "Pick a Car Class") unless @car_class
    race.save! if race.errors.empty?
    raise ActiveRecord::RecordInvalid, race unless race.persisted?

    period = Schedule.for(race).period_at(race.green_flag_at)
    drivers = @drivers.map do |answer|
      race.drivers.create!(name: answer[:name], time_zone: answer[:time_zone].presence || "Europe/London").tap do |driver|
        driver.reference_laps.create!(time_of_day_period: period, fuel_mode: "standard", lap_time: answer[:typical_lap].presence || typical_lap)
      end
    end

    # Assigning a Stint can change how many follow, so keep going while the Schedule has one more.
    number = 1
    while number <= Schedule.for(race).stints.size
      race.stints.create!(number:, driver: drivers[(number - 1) / @stints_per_turn % drivers.size])
      number += 1
    end
    race
  end
end
