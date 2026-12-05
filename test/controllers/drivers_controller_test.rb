require "test_helper"

class DriversControllerTest < ActionDispatch::IntegrationTest
  setup do
    @driver = drivers(:one)
    @race = @driver.race
  end

  test "should get index" do
    get race_drivers_url(@race)
    assert_response :success
  end

  test "should get new" do
    get new_race_driver_url(@race)
    assert_response :success
  end

  test "should create driver" do
    assert_difference("@race.drivers.count") do
      post race_drivers_url(@race), params: { driver: { name: "New Driver" } }
    end

    assert_redirected_to race_drivers_url(@race)
  end

  test "should show driver" do
    get race_driver_url(@race, @driver)
    assert_response :success
  end

  test "should get edit" do
    get edit_race_driver_url(@race, @driver)
    assert_response :success
  end

  test "should update driver" do
    patch race_driver_url(@race, @driver), params: { driver: { name: "Renamed" } }
    assert_redirected_to race_drivers_url(@race)
    assert_equal "Renamed", @driver.reload.name
  end

  test "should destroy driver, its availability, and unassign its stints" do
    stint = stints(:one)

    assert_difference({ "Driver.count" => -1, "DriverAvailability.count" => -1, "Stint.count" => 0 }) do
      delete race_driver_url(@race, @driver)
    end

    assert_redirected_to race_drivers_url(@race)
    assert_nil stint.reload.driver_id
  end
end
