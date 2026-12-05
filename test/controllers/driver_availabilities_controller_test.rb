require "test_helper"

class DriverAvailabilitiesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @driver_availability = driver_availabilities(:one)
    @race = @driver_availability.race
  end

  test "should get index" do
    get race_driver_availabilities_url(@race)
    assert_response :success
  end

  test "index renders the slot grid when race timing is set" do
    @race.update!(session_start: Time.zone.parse("2026-04-10 20:00"), race_duration: 1.hour)

    get race_driver_availabilities_url(@race)
    assert_response :success
    assert_select "[id^=slot_#{@driver_availability.driver_id}_]", 2
  end

  test "toggle_slot replaces the slot via turbo stream" do
    slot_start = Time.zone.parse("2026-04-10 21:00")

    post toggle_slot_race_driver_availabilities_url(@race), params: { driver_id: @driver_availability.driver_id, slot_start: slot_start.iso8601 }, as: :turbo_stream
    assert_response :success
    assert_includes response.body, %(target="slot_#{@driver_availability.driver_id}_#{slot_start.to_i}")
  end

  test "should get new" do
    get new_race_driver_availability_url(@race)
    assert_response :success
  end

  test "should create driver_availability" do
    assert_difference("@race.driver_availabilities.count") do
      post race_driver_availabilities_url(@race), params: { driver_availability: { driver_id: @driver_availability.driver_id, status: "tentative", window_start_at: "2026-04-10 20:00", window_end_at: "2026-04-10 20:30" } }
    end

    assert_redirected_to race_driver_availabilities_url(@race)
  end

  test "should show driver_availability" do
    get race_driver_availability_url(@race, @driver_availability)
    assert_response :success
  end

  test "should get edit" do
    get edit_race_driver_availability_url(@race, @driver_availability)
    assert_response :success
  end

  test "should update driver_availability" do
    patch race_driver_availability_url(@race, @driver_availability), params: { driver_availability: { status: "blocked" } }
    assert_redirected_to race_driver_availabilities_url(@race)
    assert @driver_availability.reload.blocked?
  end

  test "should destroy driver_availability" do
    assert_difference("DriverAvailability.count", -1) do
      delete race_driver_availability_url(@race, @driver_availability)
    end

    assert_redirected_to race_driver_availabilities_url(@race)
  end

  test "toggle_slot cycles open, tentative, blocked, then removes" do
    params = { driver_id: @driver_availability.driver_id, slot_start: "2026-04-10 21:00" }

    post toggle_slot_race_driver_availabilities_url(@race), params: params
    slot = DriverAvailability.last
    assert slot.open?

    post toggle_slot_race_driver_availabilities_url(@race), params: params
    assert slot.reload.tentative?

    post toggle_slot_race_driver_availabilities_url(@race), params: params
    assert slot.reload.blocked?

    assert_difference("DriverAvailability.count", -1) do
      post toggle_slot_race_driver_availabilities_url(@race), params: params
    end
  end
end
