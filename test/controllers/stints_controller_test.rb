require "test_helper"

class StintsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @stint = stints(:one)
    @race = @stint.race
  end

  test "should get index" do
    get race_stints_url(@race)
    assert_response :success
  end

  test "should get new" do
    get new_race_stint_url(@race)
    assert_response :success
  end

  test "should create stint" do
    assert_difference("@race.stints.count") do
      post race_stints_url(@race), params: { stint: { number: 2, driver_id: @stint.driver_id, start_at: @stint.start_at, end_at: @stint.end_at } }
    end

    assert_redirected_to race_stints_url(@race)
  end

  test "should create unassigned stint" do
    assert_difference("@race.stints.count") do
      post race_stints_url(@race), params: { stint: { number: 3, driver_id: "" } }
    end

    assert_nil Stint.last.driver_id
  end

  test "should show stint" do
    get race_stint_url(@race, @stint)
    assert_response :success
  end

  test "should get edit" do
    get edit_race_stint_url(@race, @stint)
    assert_response :success
  end

  test "should update stint" do
    patch race_stint_url(@race, @stint), params: { stint: { actual_laps: 42 } }
    assert_redirected_to race_stints_url(@race)
    assert_equal 42, @stint.reload.actual_laps
  end

  test "should destroy stint" do
    assert_difference("Stint.count", -1) do
      delete race_stint_url(@race, @stint)
    end

    assert_redirected_to race_stints_url(@race)
  end
end
