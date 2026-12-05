require "test_helper"

class ReferenceLapsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @driver = drivers(:one)
    @race = @driver.race
    @night = time_of_day_periods(:night)
    @morning = time_of_day_periods(:morning)
  end

  test "the Driver page shows entered and estimated Lap Times" do
    get race_driver_url(@race, @driver)
    assert_response :success
    assert_select "input#lap_time_#{@night.id}_standard[value='1:59.5']"
    assert_select "input#lap_time_#{@morning.id}_standard:not([value])[placeholder]"
    assert_select "td", text: /est\./
  end

  test "saves the grid; a blank cell removes its Reference Lap" do
    patch race_driver_reference_laps_url(@race, @driver), params: { lap_times: {
      @night.id => { standard: "", fuel_save: "" },
      @morning.id => { standard: "1:58.8", fuel_save: "2:00.25" }
    } }
    assert_redirected_to race_driver_url(@race, @driver)
    assert_equal [ [ "fuel_save", 120.25 ], [ "standard", 118.8 ] ],
                 @driver.reference_laps.reload.map { [ it.fuel_mode, it.lap_time.to_f ] }.sort
  end

  test "a bare number is refused, nothing is saved, and what was typed stays" do
    patch race_driver_reference_laps_url(@race, @driver), params: { lap_times: {
      @night.id => { standard: "", fuel_save: "" },
      @morning.id => { standard: "118.8", fuel_save: "" }
    } }
    assert_response :unprocessable_entity
    assert_match "Morning standard: Lap time must be typed as m:ss.sss", response.body
    assert_select "input#lap_time_#{@morning.id}_standard[value='118.8']"
    assert_equal 1, @driver.reference_laps.count
  end

  test "periods missing from the form are left alone" do
    patch race_driver_reference_laps_url(@race, @driver), params: { lap_times: { @morning.id => { standard: "2:00" } } }
    assert_equal 2, @driver.reference_laps.count
  end

  test "a Driver's Lap Times are reached only through their own race's token" do
    get race_driver_url(races(:two), @driver)
    assert_response :not_found
    patch race_driver_reference_laps_url(races(:two), @driver), params: { lap_times: { @night.id => { standard: "" } } }
    assert_response :not_found
    assert_equal 1, @driver.reference_laps.count
  end
end
