require "test_helper"

class StintsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @stint = stints(:one)
  end

  test "should get index" do
    get stints_url
    assert_response :success
  end

  test "should get new" do
    get new_stint_url
    assert_response :success
  end

  test "should create stint" do
    assert_difference("Stint.count") do
      post stints_url, params: { stint: { actual_in_lap: @stint.actual_in_lap, actual_laps: @stint.actual_laps, calculated_laps: @stint.calculated_laps, driver_id: @stint.driver_id, end_at: @stint.end_at, ideal_in_lap: @stint.ideal_in_lap, ingame_end_at: @stint.ingame_end_at, ingame_start_at: @stint.ingame_start_at, number: @stint.number, race_id: @stint.race_id, start_at: @stint.start_at } }
    end

    assert_redirected_to stint_url(Stint.last)
  end

  test "should show stint" do
    get stint_url(@stint)
    assert_response :success
  end

  test "should get edit" do
    get edit_stint_url(@stint)
    assert_response :success
  end

  test "should update stint" do
    patch stint_url(@stint), params: { stint: { actual_in_lap: @stint.actual_in_lap, actual_laps: @stint.actual_laps, calculated_laps: @stint.calculated_laps, driver_id: @stint.driver_id, end_at: @stint.end_at, ideal_in_lap: @stint.ideal_in_lap, ingame_end_at: @stint.ingame_end_at, ingame_start_at: @stint.ingame_start_at, number: @stint.number, race_id: @stint.race_id, start_at: @stint.start_at } }
    assert_redirected_to stint_url(@stint)
  end

  test "should destroy stint" do
    assert_difference("Stint.count", -1) do
      delete stint_url(@stint)
    end

    assert_redirected_to stints_url
  end
end
