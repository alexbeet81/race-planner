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

  test "Set Availability from the open page answers with only that Driver's parts and Still to fill in" do
    ann = @race.drivers.create!(name: "Ann")
    get race_driver_availabilities_url(@race)
    post race_driver_availabilities_url(@race), params: { driver: ann.token, status: "open", to: "2026-09-19T08:00:00Z" }, headers: availability_page

    assert_equal "text/vnd.turbo-stream.html", response.media_type
    assert_equal %W[lane_#{ann.token} phone_driver_#{ann.token} phone_lane_#{ann.token} still_to_fill], (sent_parts - [ "countdown" ]).sort
    assert_match "Ann: 23.5 h", response.body
  end

  test "a Driver blocked over their Stint: the answer holds the selected Stint's new panel" do
    get race_driver_availabilities_url(@race, edit: "stints")
    post race_driver_availabilities_url(@race), headers: availability_page(stint: 1, edit: "stints"),
         params: { driver: drivers(:one).token, status: "blocked", to: "2026-09-19T08:00:00Z" }
    assert_includes sent_parts, "stint_panel_1"
    assert_match "Blocked", css_select("turbo-stream[target=stint_panel_1]").to_s
  end

  test "one Availability edit on a 24-hour Race with 3 Drivers and every Stint assigned sends under 50 KB, even over the whole Race" do
    all = [ drivers(:one), *%w[Ann Bea].map { @race.drivers.create!(name: it, time_zone: "Europe/London") } ]
    all.drop(1).each { it.reference_laps.create!(time_of_day_period: time_of_day_periods(:morning), fuel_mode: "standard", lap_time: "1:58.0") }
    Schedule.for(@race).stints.each { @race.stints.find_or_initialize_by(number: it.number).update!(driver: all[it.number % 3]) }
    patch race_chosen_driver_url(@race), params: { driver: all.first.token } # the phone layout edits your Availability too

    [ "2026-09-19T08:00:00Z", "2026-09-20T07:30:00Z" ].each do |to|
      get race_driver_availabilities_url(@race)
      page = availability_page
      post race_driver_availabilities_url(@race), params: { driver: all.first.token, status: "blocked", from: "2026-09-19T08:00:00Z", to: }, headers: page
      assert_includes sent_parts, "phone_half_hours"
      total = response.body.bytesize + page.values.first.bytesize
      assert_operator total, :<, 50_000
    end
  end

  test "an open page catching up gets only what changed, without using up another tab's Undo" do
    get race_driver_availabilities_url(@race)
    page = availability_page
    get race_driver_availabilities_url(@race, parts: 1), headers: page
    assert_empty sent_parts - [ "countdown" ]

    patch race_stint_url(@race, 1), params: { stint: { driver: "" } } # on the Schedule, whose next page shows the Undo
    get race_driver_availabilities_url(@race, parts: 1), headers: page
    assert_empty %W[lane_unassigned lane_#{drivers(:one).token} unassign_all] - sent_parts
    assert_select "turbo-stream[target=undo]", false
    get race_stints_url(@race)
    assert_select "#undo_toast"
  end

  test "a renamed Driver sends the lanes and header whole, once" do
    get race_driver_availabilities_url(@race)
    page = availability_page
    drivers(:one).update!(name: "Zed")
    get race_driver_availabilities_url(@race, parts: 1), headers: page
    assert_equal %w[availability race_header], (sent_parts - [ "countdown" ]).sort
  end

  test "versions don't depend on the CSRF token" do
    ActionController::Base.allow_forgery_protection = true
    2.times.map { get race_driver_availabilities_url(@race, edit: "stints"); availability_page }.then { |first, second| assert_equal first, second }
  ensure
    ActionController::Base.allow_forgery_protection = false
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
