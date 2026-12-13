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

  test "Set Availability sets a status over a range of slots, either way round, replacing what was there" do
    driver = drivers(:one)
    race = races(:one)
    race.driver_availabilities.create!(driver:, window_start_at: "2026-09-19 08:30", window_end_at: "2026-09-19 09:00", status: :blocked)

    post race_driver_availabilities_url(race), params: { driver: driver.token, status: "open", from: "2026-09-19T09:00:00Z", to: "2026-09-19T08:00:00Z" }

    assert_redirected_to race_driver_availabilities_url(race, driver_id: driver.token, status: "open") # the phone
    slots = race.driver_availabilities.where(driver:).where(window_start_at: Time.zone.parse("2026-09-19 08:00")..)
    assert_equal [ [ "08:00", "08:30", "open" ], [ "08:30", "09:00", "open" ], [ "09:00", "09:30", "open" ] ],
                 slots.order(:window_start_at).map { [ it.window_start_at.strftime("%H:%M"), it.window_end_at.strftime("%H:%M"), it.status ] }
  end

  test "the desktop's Set Availability answers without a redirect" do
    post race_driver_availabilities_url(races(:one)), as: :json,
         params: { driver: drivers(:one).token, status: "open", to: "2026-09-19T08:00:00Z" }
    assert_response :no_content
  end

  test "setting one slot to Clear removes it" do
    driver = drivers(:one)
    race = races(:one)
    race.driver_availabilities.create!(driver:, window_start_at: "2026-09-19 08:30", window_end_at: "2026-09-19 09:00")

    assert_difference("DriverAvailability.count", -1) do
      post race_driver_availabilities_url(race), params: { driver: driver.token, status: "clear", to: "2026-09-19T08:30:00Z" }
    end
  end

  test "a Driver token from another Race, or an integer ID, is not found" do
    [ drivers(:two).token, drivers(:one).id ].each do |driver|
      post race_driver_availabilities_url(races(:one)), params: { driver:, status: "open", to: "2026-09-19T08:00:00Z" }
      assert_response :not_found
    end
  end

  test "the Availability filter names a Driver by token" do
    sam = @race.drivers.create!(name: "Sam", time_zone: "Europe/London")
    get race_driver_availabilities_url(@race, driver_id: sam.token)
    assert_select "a[href*='driver_id=#{sam.token}'][aria-current=true]"
    assert_select "a[href*='driver_id=#{sam.id}&'], a[href$='driver_id=#{sam.id}']", count: 0
  end
end
