require "test_helper"

class NewRaceFormTest < ActiveSupport::TestCase
  def preset = Preset.find("le-mans-24")

  def answers(**overrides)
    { preset: "le-mans-24", slot: 0, car_class: "GT3",
      drivers: [ { name: "Alex", time_zone: "Europe/London", typical_lap: "3:55.0" },
                 { name: "Ted", time_zone: "America/New_York", typical_lap: "" },
                 { name: "Sam", time_zone: "Europe/Berlin", typical_lap: "3:56.0" } ],
      stints_per_turn: 2 }.merge(overrides)
  end

  test "creates the Race with the Preset's timing, figures and periods copied" do
    race = NewRaceForm.new(**answers).save
    slot = preset.slots.first
    gt3 = preset.car_class("GT3")

    assert race.persisted?
    assert_equal [ preset.name, slot.session_start, slot.green_flag_at, preset.hours.hours, slot.time_of_day ],
                 [ race.name, race.session_start, race.green_flag_at, race.race_duration, race.green_flag_time_of_day.strftime("%H:%M") ]
    assert_equal [ gt3.fuel_tank, gt3.fuel_per_lap, gt3.pit_stop_seconds.seconds ], [ race.fuel_tank, race.fuel_per_lap, race.pit_stop_time ]
    assert_equal preset.periods.map { [ it[:name], it[:start], it[:factor].to_d ] },
                 race.time_of_day_periods.map { [ it.name, it.start_time_of_day.strftime("%H:%M"), it.factor ] }
  end

  test "each Driver gets a colour and their typical lap, or the Car Class lap, in the Green Flag's period" do
    race = NewRaceForm.new(**answers).save
    green_flag_period = Schedule.for(race).period_at(race.green_flag_at)

    laps = race.drivers.order(:id).map { |driver| [ driver.name, driver.colour.present?, driver.reference_laps.map { [ it.time_of_day_period, it.fuel_mode, it.lap_time ] } ] }
    assert_equal [
      [ "Alex", true, [ [ green_flag_period, "standard", 235 ] ] ],
      [ "Ted", true, [ [ green_flag_period, "standard", ReferenceLap.new(lap_time: preset.car_class("GT3").typical_lap).lap_time ] ] ],
      [ "Sam", true, [ [ green_flag_period, "standard", 236 ] ] ]
    ], laps
    assert_not ReferenceLap.where(driver: race.drivers, starting_guess: true).exists?
    assert_equal 3, race.drivers.distinct.count(:colour)
  end

  test "Stints rotate through the Drivers in order, N per turn, to the flag" do
    race = NewRaceForm.new(**answers(stints_per_turn: 2)).save
    schedule = Schedule.for(race)

    assert schedule.stints.last.last
    assert_equal race.stints.count, schedule.stints.size
    expected = schedule.stints.each_index.map { %w[Alex Ted Sam][it / 2 % 3] }
    assert_equal expected, schedule.stints.map { it.driver.name }
    assert_equal race.green_flag_at, schedule.stints.first.start_at
  end

  test "edited Car Class figures win over the Preset's" do
    race = NewRaceForm.new(**answers(fuel_tank: "100", fuel_per_lap: "4", pit_stop_seconds: "60")).save

    assert_equal [ 100, 4, 60.seconds ], [ race.fuel_tank, race.fuel_per_lap, race.pit_stop_time ]
    assert_equal 25, Schedule.for(race).stints.first.laps
  end

  test "custom timing without a Preset" do
    race = NewRaceForm.new(**answers(preset: nil, slot: nil, name: "League 6h", session_start: "2027-02-06 12:00", green_flag_at: "2027-02-06 12:30",
                                hours: "6", time_of_day: "14:00", car_class: "GT3")).save

    assert race.persisted?, race.errors.full_messages.to_sentence
    assert_equal [ "League 6h", Time.zone.parse("2027-02-06 12:30"), 6.hours, "14:00" ],
                 [ race.name, race.green_flag_at, race.race_duration, race.green_flag_time_of_day.strftime("%H:%M") ]
    assert_equal Race::DEFAULT_PERIODS.map(&:first), race.time_of_day_periods.map(&:name)
    assert Schedule.for(race).stints.last.last
  end

  test "the unsaved Schedule matches the saved one and writes nothing" do
    new_race = NewRaceForm.new(**answers)
    preview = assert_no_difference %w[Race.count Driver.count Stint.count ReferenceLap.count TimeOfDayPeriod.count] do
      new_race.schedule
    end
    saved = Schedule.for(NewRaceForm.new(**answers).save)

    row = ->(it) { [ it.number, it.driver.name, it.start_at, it.laps, it.planned_end_at ] }
    assert_equal saved.stints.map(&row), preview.stints.map(&row)
  end

  test "invalid answers save nothing and say why" do
    assert_no_difference %w[Race.count Driver.count] do
      race = NewRaceForm.new(**answers(drivers: [ { name: "Alex", time_zone: "Europe/London", typical_lap: "fast" } ])).save
      assert_not race.persisted?
      assert_match "Alex: Lap time must be typed as m:ss.sss", race.errors.full_messages.to_sentence
    end
  end

  test "an unsaved Schedule that can't be built says why" do
    new_race = NewRaceForm.new(**answers(drivers: []))

    assert_nil new_race.schedule
    assert_equal "Add at least one Driver", new_race.error
  end
end
