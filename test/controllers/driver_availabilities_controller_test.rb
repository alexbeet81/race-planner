require "test_helper"

class DriverAvailabilitiesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @driver_availability = driver_availabilities(:one)
  end

  test "should get index" do
    get driver_availabilities_url
    assert_response :success
  end

  test "should get new" do
    get new_driver_availability_url
    assert_response :success
  end

  test "should create driver_availability" do
    assert_difference("DriverAvailability.count") do
      post driver_availabilities_url, params: { driver_availability: { driver_id: @driver_availability.driver_id, race_id: @driver_availability.race_id, status: @driver_availability.status, window_end_at: @driver_availability.window_end_at, window_start_at: @driver_availability.window_start_at } }
    end

    assert_redirected_to driver_availability_url(DriverAvailability.last)
  end

  test "should show driver_availability" do
    get driver_availability_url(@driver_availability)
    assert_response :success
  end

  test "should get edit" do
    get edit_driver_availability_url(@driver_availability)
    assert_response :success
  end

  test "should update driver_availability" do
    patch driver_availability_url(@driver_availability), params: { driver_availability: { driver_id: @driver_availability.driver_id, race_id: @driver_availability.race_id, status: @driver_availability.status, window_end_at: @driver_availability.window_end_at, window_start_at: @driver_availability.window_start_at } }
    assert_redirected_to driver_availability_url(@driver_availability)
  end

  test "should destroy driver_availability" do
    assert_difference("DriverAvailability.count", -1) do
      delete driver_availability_url(@driver_availability)
    end

    assert_redirected_to driver_availabilities_url
  end
end
