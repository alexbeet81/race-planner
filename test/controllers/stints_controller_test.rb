require "test_helper"

class StintsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @race = races(:one)
    @jo = @race.drivers.create!(name: "Jo").tap do |driver|
      driver.reference_laps.create!(time_of_day_period: time_of_day_periods(:morning), fuel_mode: "standard", lap_time: "1:50.0")
    end
  end

  def save(number, **stint) = patch(race_stint_url(@race, number), params: { stint: })

  test "a change offers an Undo describing it, with only the changed fields' previous values" do
    save 1, driver: @jo.token, fuel_mode: "standard", actual_laps: ""

    assert_equal({ "stint" => 1, "description" => "Stint 1: Driver → Jo", "values" => { "driver" => drivers(:one).token } }, flash[:undo])
  end

  test "undoing sends the previous values back as an ordinary update" do
    save 1, driver: @jo.token
    save 1, **flash[:undo]["values"].symbolize_keys

    assert_equal drivers(:one), stints(:one).reload.driver
    assert_equal "Stint 1: Driver → Alex", flash[:undo]["description"]
  end

  test "an Actual End change undoes back to no Actual End" do
    save 2, actual_end_date: "2026-09-19", actual_end_time: "09:10", actual_laps: "29", change_tyres: "1"

    assert_equal "Stint 2: Change tyres → yes, Actual End → 09:10, Actual Laps → 29", flash[:undo]["description"]
    save 2, **flash[:undo]["values"].symbolize_keys
    stint = @race.stints.find_by!(number: 2)
    assert_equal [ nil, nil, false ], [ stint.actual_end_at, stint.actual_laps, stint.change_tyres ]
  end

  test "recording a stop saves the exact Actual End, and Undo clears all three values" do
    save 1, actual_end_at: "2026-09-19T08:59:48.250Z", actual_laps: "28", actual_in_lap: "28"

    assert_equal Time.utc(2026, 9, 19, 8, 59, 48.25), stints(:one).reload.actual_end_at
    assert_equal "Stint 1 recorded at 08:59:48. Later Stints moved for everyone.", flash[:undo]["description"]
    save 1, **flash[:undo]["values"].symbolize_keys
    assert_equal [ nil, nil, nil ], stints(:one).reload.then { [ it.actual_end_at, it.actual_laps, it.actual_in_lap ] }
  end

  test "a save tells open pages which row changed and who changed it" do
    patch race_chosen_driver_url(@race), params: { driver: @jo.token }
    assert_broadcast_on("presence:#{@race.token}", changed: "stint_2", by: "Jo", from: "tab1") do
      patch race_stint_url(@race, 2), params: { stint: { fuel_mode: "fuel_save" } }, headers: { "X-Presence-Id" => "tab1" }
    end
  end

  test "a save that changes nothing offers no Undo" do
    save 1, driver: drivers(:one).token
    assert_redirected_to race_stints_url(@race)
    assert_nil flash[:undo]
  end

  test "a save from the Availability side panel goes back there" do
    patch race_stint_url(@race, 2), params: { stint: { driver: drivers(:one).token } },
                                    headers: { "Referer" => race_driver_availabilities_url(@race, edit: "stints") }
    assert_redirected_to race_driver_availabilities_url(@race, edit: "stints")
  end

  test "a Stint's panel loads by its number, without a session cookie; a Stint not in the Schedule gets the hint" do
    get race_stint_url(@race, 1), headers: { "Turbo-Frame" => "stint_panel" }
    assert_select "turbo-frame#stint_panel h3", /\AStint 1 · \d+ laps\z/
    assert_nil response.headers["Set-Cookie"].to_s[/_session=/]

    get race_stint_url(@race, 999), headers: { "Turbo-Frame" => "stint_panel" }
    assert_response :success
    assert_select "turbo-frame#stint_panel", "Click a Stint to edit it."
  end

  test "a save from the Availability page answers with the changed lanes, the Stint's panel and the Undo, not a redirect" do
    get race_driver_availabilities_url(@race, edit: "stints")
    patch race_stint_url(@race, 1), params: { lanes: 1, stint: { driver: "" } }, headers: availability_page(stint: 1, edit: "stints")

    assert_response :success
    assert_nil @race.stints.find_by(number: 1).driver
    assert_empty %W[lane_unassigned lane_#{drivers(:one).token} stint_panel_1 unassign_all unassign_all_title schedule_summary] - sent_parts
    assert_not_includes sent_parts, "still_to_fill"
    assert_select "turbo-stream[target=undo]", /Stint 1: Driver → Unassigned/
    assert_nil flash[:undo] # already shown: not again on the next page
  end

  test "Unassign all Stints and its Undo answer the Availability page with its changed parts" do
    get race_driver_availabilities_url(@race, edit: "stints")
    patch unassign_all_race_stints_url(@race), headers: availability_page
    assert_includes sent_parts, "lane_unassigned"
    assert_select "turbo-stream[target=undo]", /1 Stint unassigned/

    get race_driver_availabilities_url(@race, edit: "stints")
    patch reassign_race_stints_url(@race), params: { drivers: { "1" => drivers(:one).token } }, headers: availability_page
    assert_includes sent_parts, "lane_unassigned"
    assert_select "turbo-stream[target=race_flash]", /Drivers put back/
    assert_equal drivers(:one), stints(:one).reload.driver
  end

  # Autosave shows the refusal next to the field and keeps what was typed, so nothing is rendered over the page.
  test "a refused value answers 422 with the reason, and Pace Adjustment is limited to -5 to 5 seconds" do
    save 2, pace_adjustment: "5.5"

    assert_response :unprocessable_entity
    assert_equal "Pace adjustment must be between -5 and 5 seconds", response.body
    assert_nil @race.stints.find_by(number: 2)
    save 2, pace_adjustment: "-5"
    assert_equal(-5, @race.stints.find_by!(number: 2).pace_adjustment)
  end
end

class UnassignAllStintsTest < ActionDispatch::IntegrationTest
  setup do
    @race = races(:one)
    @race.stints.create!(number: 2, fuel_mode: "fuel_save", change_tyres: true)
  end

  test "unassigning all clears every Stint's Driver and nothing else, then Undo puts them back" do
    patch unassign_all_race_stints_url(@race)

    assert_redirected_to race_driver_availabilities_url(@race)
    assert_equal [ nil, nil ], @race.stints.order(:number).pluck(:driver_id)
    assert_equal [ "fuel_save", true ], @race.stints.find_by!(number: 2).then { [ it.fuel_mode, it.change_tyres ] }
    assert_equal({ "description" => "1 Stint unassigned.", "drivers" => { "1" => drivers(:one).token } }, flash[:undo])

    patch reassign_race_stints_url(@race), params: { drivers: flash[:undo]["drivers"] }
    assert_equal drivers(:one), stints(:one).reload.driver
  end

  test "unassigning all, and its Undo, go back to the lanes in the mode they were in" do
    lanes = race_driver_availabilities_url(@race, edit: "stints", clock: "local")
    patch unassign_all_race_stints_url(@race), headers: { "Referer" => lanes }
    assert_redirected_to lanes
    patch reassign_race_stints_url(@race), params: { drivers: { "1" => drivers(:one).token } }, headers: { "Referer" => lanes }
    assert_redirected_to lanes
  end

  test "a Driver token from another Race, or an integer ID, is not found" do
    [ drivers(:two).token, drivers(:one).id ].each do |driver|
      patch race_stint_url(@race, 1), params: { stint: { driver: } }
      assert_response :not_found
    end
    assert_equal drivers(:one), stints(:one).reload.driver
  end

  test "Undo ignores Drivers from another Race" do
    stints(:one).update_columns(driver_id: nil)
    patch reassign_race_stints_url(@race), params: { drivers: { "1" => drivers(:two).token } }
    assert_nil stints(:one).reload.driver_id
  end
end
