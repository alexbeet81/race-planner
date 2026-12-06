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

  test "toggle_slot replaces the slot via turbo stream" do
    slot_start = Time.zone.parse("2026-04-10 21:00")

    post toggle_slot_race_driver_availabilities_url(@race), params: { driver_id: @driver_availability.driver_id, slot_start: slot_start.iso8601 }, as: :turbo_stream
    assert_response :success
    assert_includes response.body, %(target="slot_#{@driver_availability.driver_id}_#{slot_start.to_i}")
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
