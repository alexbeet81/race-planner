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

  test "paint sets a status over a range of slots, either way round, replacing what was there" do
    driver = drivers(:one)
    race = races(:one)
    race.driver_availabilities.create!(driver:, window_start_at: "2026-09-19 08:30", window_end_at: "2026-09-19 09:00", status: :blocked)

    post paint_race_driver_availabilities_url(race), params: { driver_id: driver.id, status: "open", from: "2026-09-19T09:00:00Z", to: "2026-09-19T08:00:00Z" }

    assert_redirected_to race_driver_availabilities_url(race, driver_id: driver.id, status: "open")
    slots = race.driver_availabilities.where(driver:).where(window_start_at: Time.zone.parse("2026-09-19 08:00")..)
    assert_equal [ [ "08:00", "08:30", "open" ], [ "08:30", "09:00", "open" ], [ "09:00", "09:30", "open" ] ],
                 slots.order(:window_start_at).map { [ it.window_start_at.strftime("%H:%M"), it.window_end_at.strftime("%H:%M"), it.status ] }
  end

  test "painting one slot with Clear removes it" do
    driver = drivers(:one)
    race = races(:one)
    race.driver_availabilities.create!(driver:, window_start_at: "2026-09-19 08:30", window_end_at: "2026-09-19 09:00")

    assert_difference("DriverAvailability.count", -1) do
      post paint_race_driver_availabilities_url(race), params: { driver_id: driver.id, status: "clear", to: "2026-09-19T08:30:00Z" }
    end
  end
end
