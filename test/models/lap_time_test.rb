require "test_helper"

# The Lap Time rules, on the default periods: Morning 04:00 1.00, Afternoon 11:00 1.01, Evening 18:00 0.99, Night 21:00 0.99.
class LapTimeTest < ActiveSupport::TestCase
  setup do
    @race = Race.create!(race_settings)
    @driver = @race.drivers.create!(name: "Alex")
    @periods = @race.time_of_day_periods.index_by { it.name.downcase.to_sym }
  end

  def enter(period, lap, mode = "standard")
    @driver.reference_laps.create!(time_of_day_period: @periods[period], fuel_mode: mode, lap_time: lap)
  end

  def lap_time(period, mode = :standard) = @driver.reload.lap_time(@periods[period], mode)

  test "a Reference Lap is the Lap Time for its own cell" do
    enter :night, "1:59.5"
    assert_equal Driver::LapTime.new(BigDecimal("119.5"), false), lap_time(:night)
  end

  test "other periods are estimated from the nearest Reference Lap, scaled by the period factors" do
    enter :morning, "2:00.0"
    assert_equal Driver::LapTime.new(BigDecimal("121.2"), true), lap_time(:afternoon)
    assert_equal BigDecimal("118.8"), lap_time(:night).seconds
  end

  test "nearest wraps round midnight" do
    enter :night, "2:00.0"
    enter :afternoon, "2:30.0"
    # Morning is one step after Night (across midnight) but one before Afternoon: a tie, so the earlier, Night.
    assert_equal BigDecimal("121.212"), lap_time(:morning).seconds
    enter :morning, "2:00.0"
    # Evening sits between Afternoon (before) and Night (after): the tie goes to Afternoon.
    assert_equal (150 * 0.99 / 1.01).round(3).to_d, lap_time(:evening).seconds
  end

  test "the nearest Reference Lap wins over a farther one" do
    enter :morning, "2:00.0"
    enter :evening, "1:50.0"
    assert_equal BigDecimal("110"), lap_time(:night).seconds
  end

  test "fuel-save with no fuel-save Reference Laps uses the standard Lap Time × the fuel-save factor" do
    enter :morning, "2:00.0"
    assert_equal Driver::LapTime.new(BigDecimal("120.72"), true), lap_time(:morning, :fuel_save)
    assert_equal (121.2 * 1.006).round(3).to_d, lap_time(:afternoon, :fuel_save).seconds
  end

  test "fuel-save Reference Laps are estimated only from other fuel-save ones" do
    enter :morning, "2:00.0"
    enter :night, "2:03.0", "fuel_save"
    assert_equal BigDecimal("123"), lap_time(:evening, :fuel_save).seconds
    assert_equal BigDecimal("124.242"), lap_time(:morning, :fuel_save).seconds
  end

  test "with no Reference Laps there is nothing to estimate from" do
    assert_nil lap_time(:morning)
    assert_nil lap_time(:morning, :fuel_save)
  end

  test "lap times are typed as m:ss.sss; a bare number is refused" do
    { "1:58.8" => 118.8, "1:58" => 118, "10:02.125" => 602.125 }.each do |typed, seconds|
      assert_equal seconds.to_d, ReferenceLap.new(lap_time: typed).lap_time
    end
    %w[118.8 1:5.8 1:60.0 abc 0:00].each do |typed|
      lap = @driver.reference_laps.build(time_of_day_period: @periods[:morning], fuel_mode: "standard", lap_time: typed)
      assert_not lap.valid?, "#{typed} should be refused"
    end
  end

  test "a whole grid is saved at once, blanks remove, and a mistake saves nothing" do
    enter :night, "2:00.0"
    assert_empty @driver.enter_reference_laps(@periods[:morning] => { "standard" => "1:58.8", "fuel_save" => "2:00" },
                                              @periods[:night] => { "standard" => "", "fuel_save" => "" })
    assert_equal [ [ "Morning", "fuel_save", 120 ], [ "Morning", "standard", 118.8 ] ],
                 @driver.reference_laps.reload.map { [ it.time_of_day_period.name, it.fuel_mode, it.lap_time ] }.sort

    errors = @driver.enter_reference_laps(@periods[:morning] => { "standard" => "", "fuel_save" => "118.8" })
    assert_equal [ "Morning fuel-save: Lap time must be typed as m:ss.sss, e.g. 1:58.8" ], errors
    assert_equal 2, @driver.reference_laps.reload.size
  end

  test "the last standard Reference Lap is kept only while the Driver is on a Stint in the Schedule" do
    @race.update!(race_duration_hours: "2") # Stints 1 to 3
    enter :night, "2:00.0"
    @race.stints.create!(number: 1, driver: @driver)
    assert_equal [ "Alex is on a Stint, so needs at least one standard Reference Lap" ],
                 @driver.enter_reference_laps(@periods[:night] => { "standard" => "" })

    @race.stints.find_by!(number: 1).update_columns(number: 9) # past the flag: not in the Schedule
    assert_empty @driver.reload.enter_reference_laps(@periods[:night] => { "standard" => "" })
  end

  test "removing a period removes its Reference Laps" do
    enter :night, "2:00.0"
    assert_difference("ReferenceLap.count", -1) { @periods[:night].destroy }
  end
end
