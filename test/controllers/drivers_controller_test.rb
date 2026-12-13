require "test_helper"

class DriversControllerTest < ActionDispatch::IntegrationTest
  setup do
    @driver = drivers(:one)
    @race = @driver.race
  end

  test "the Drivers tab lists the race's Drivers and an add form" do
    get race_drivers_url(@race)
    assert_response :success
    assert_select "#drivers input[value=Alex]"
    assert_select "#new_driver input[type=color][value='#{Driver::PALETTE[1]}']"
  end

  test "adds a Driver" do
    assert_difference("@race.drivers.count") do
      post race_drivers_url(@race), params: { driver: { name: "Jo", time_zone: "Asia/Tokyo", colour: "#38bdf8", max_stints_in_a_row: "" } }
    end
    assert_redirected_to race_drivers_url(@race)
    driver = @race.drivers.find_by!(name: "Jo")
    assert_equal [ "Asia/Tokyo", "#38bdf8", nil ], [ driver.time_zone, driver.colour, driver.max_stints_in_a_row ]
  end

  test "an added Driver starts with Starting Guesses from the team's Lap Times, so can drive a Stint straight away" do
    post race_drivers_url(@race), params: { driver: { name: "Jo", time_zone: "Europe/London" } }
    driver = @race.drivers.find_by!(name: "Jo")
    assert_equal [ [ "Morning", 120.707 ], [ "Night", 119.5 ] ],
                 driver.reference_laps.standard.where(starting_guess: true).map { [ it.time_of_day_period.name, it.lap_time.to_f ] }.sort

    patch race_stint_url(@race, 1), params: { stint: { driver: driver.token } }
    assert_equal driver, stints(:one).reload.driver
  end

  test "an invalid Driver is refused with a message" do
    assert_no_difference("Driver.count") do
      post race_drivers_url(@race), params: { driver: { name: "", time_zone: "Nowhere" } }
    end
    assert_match "Name can't be blank", flash[:alert]
    assert_match "Time zone isn't a known time zone", flash[:alert]
  end

  test "edits a Driver" do
    patch race_driver_url(@race, @driver), params: { driver: { name: "Renamed", colour: "#4ade80", max_stints_in_a_row: "3" } }
    assert_redirected_to race_drivers_url(@race)
    assert_equal [ "Renamed", "#4ade80", 3 ], @driver.reload.values_at(:name, :colour, :max_stints_in_a_row)
  end

  test "removes a Driver, its availability, and unassigns its stints" do
    stint = stints(:one)

    assert_difference({ "Driver.count" => -1, "DriverAvailability.count" => -1, "Stint.count" => 0 }) do
      delete race_driver_url(@race, @driver)
    end

    assert_redirected_to race_drivers_url(@race)
    assert_nil stint.reload.driver_id
  end

  test "a refused autosave answers 422 with the reason, keeping the Driver" do
    patch race_driver_url(@race, @driver), params: { driver: { name: "" } }
    assert_response :unprocessable_entity
    assert_equal "Name can't be blank", response.body
    assert_equal "Alex", @driver.reload.name
  end

  test "a Driver is named by their token, never their database ID" do
    assert_equal "/races/#{@race.token}/drivers/#{@driver.token}", race_driver_path(@race, @driver)
    assert_equal "/races/#{@race.token}/drivers/#{@driver.token}/lap-times", race_driver_reference_laps_path(@race, @driver)

    get race_drivers_url(@race)
    assert_select "#driver_#{@driver.token}"
    assert_select "[id$='_#{@driver.id}'], [href$='/#{@driver.id}'], [action$='/#{@driver.id}']", count: 0

    get race_driver_url(@race, @driver)
    assert_response :success
  end

  test "an integer ID returns 404 on the Driver page and Lap Times" do
    get "/races/#{@race.token}/drivers/#{@driver.id}"
    assert_response :not_found
    patch "/races/#{@race.token}/drivers/#{@driver.id}/lap-times", params: { lap_times: {} }
    assert_response :not_found
    assert_no_difference("Driver.count") { delete "/races/#{@race.token}/drivers/#{@driver.id}" }
    assert_response :not_found
  end

  test "a Driver token from another race returns 404" do
    get race_driver_url(races(:two), @driver)
    assert_response :not_found
    assert_no_difference("Driver.count") { delete race_driver_url(races(:two), @driver) }
    assert_response :not_found
  end

  test "renaming a Driver keeps their links working" do
    path = race_driver_path(@race, @driver)
    @driver.update!(name: "Renamed")
    get path
    assert_response :success
  end

  test "every new Driver gets a unique token" do
    a = @race.drivers.create!(name: "Jo", time_zone: "Europe/London")
    b = @race.drivers.create!(name: "Kim", time_zone: "Europe/London")
    assert a.token.present?
    assert_not_equal a.token, b.token
  end
end
