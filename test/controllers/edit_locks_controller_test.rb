require "test_helper"

# The edit lock on a Race's Availability Lanes (ADR 0003): one per Race, held by a tab's presence id.
class EditLocksControllerTest < ActionDispatch::IntegrationTest
  setup { @race = races(:one) }

  test "the first tab to take the lock wins; another gets 409 until it's released" do
    assert_broadcast_on(PresenceChannel.stream(@race), locked: "tab1") { take "tab1" }
    assert_response :no_content
    take "tab2"
    assert_response :conflict
    take "tab1" # taking it again is fine
    assert_response :no_content
  end

  test "keeping the lock alive needs you to hold it" do
    take "tab1"
    patch race_edit_lock_url(@race), headers: { "X-Presence-Id" => "tab1" }
    assert_response :no_content
    patch race_edit_lock_url(@race), headers: { "X-Presence-Id" => "tab2" }
    assert_response :conflict
  end

  test "a lock idle for 10 s is cleared by the next tab that tries to take it" do
    freeze_time
    take "tab1"
    travel 9.seconds
    take "tab2"
    assert_response :conflict

    patch race_edit_lock_url(@race), headers: { "X-Presence-Id" => "tab1" } # activity
    travel 10.seconds
    take "tab2"
    assert_response :no_content
  end

  test "setting Availability answers 409 to a tab that doesn't hold the lock" do
    take "tab1"
    assert_no_difference("DriverAvailability.count") do
      set_availability "tab2"
      assert_response :conflict
      set_availability nil # the phone, sending no presence id
      assert_response :conflict
    end
  end

  test "a successful save releases the caller's lock" do
    take "tab1"
    assert_broadcast_on(PresenceChannel.stream(@race), unlocked: "tab1") { set_availability "tab1" }
    assert_response :no_content
    take "tab2"
    assert_response :no_content
  end

  test "Stint updates from the lanes and Unassign all answer 409 with the reason to a tab that doesn't hold the lock" do
    take "tab1"
    patch race_stint_url(@race, 1), params: { lanes: 1, stint: { driver_id: "" } }, headers: { "X-Presence-Id" => "tab2" }
    assert_response :conflict
    assert_equal "Someone else is editing", response.body
    patch unassign_all_race_stints_url(@race), headers: { "X-Presence-Id" => "tab2" }
    assert_response :conflict
    assert_equal drivers(:one), stints(:one).reload.driver
  end

  test "a Stint update from the Schedule isn't locked" do
    take "tab1"
    patch race_stint_url(@race, 1), params: { stint: { driver_id: "" } }, headers: { "X-Presence-Id" => "tab2" }
    assert_nil stints(:one).reload.driver
  end

  test "a Stint update and Unassign all release the holder's lock; a lock can be given up unused" do
    take "tab1"
    assert_broadcast_on(PresenceChannel.stream(@race), unlocked: "tab1") do
      patch race_stint_url(@race, 1), params: { lanes: 1, stint: { driver_id: "" } }, as: :json, headers: { "X-Presence-Id" => "tab1" }
    end
    take "tab1"
    assert_broadcast_on(PresenceChannel.stream(@race), unlocked: "tab1") do
      patch unassign_all_race_stints_url(@race), headers: { "X-Presence-Id" => "tab1" }
    end
    take "tab1"
    delete race_edit_lock_url(@race), headers: { "X-Presence-Id" => "tab2" } # not yours: kept
    assert_response :no_content
    take "tab2"
    assert_response :conflict
    delete race_edit_lock_url(@race), headers: { "X-Presence-Id" => "tab1" }
    take "tab2"
    assert_response :no_content
  end

  private

  def take(tab) = post race_edit_lock_url(@race), headers: { "X-Presence-Id" => tab }

  def set_availability(tab)
    post race_driver_availabilities_url(@race), as: :json, headers: { "X-Presence-Id" => tab }.compact,
         params: { driver_id: drivers(:one).id, status: "open", to: "2026-09-19T08:00:00Z" }
  end
end
