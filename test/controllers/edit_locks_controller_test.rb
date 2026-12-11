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
      paint "tab2"
      assert_response :conflict
      paint nil # the phone, sending no presence id
      assert_response :conflict
    end
  end

  test "a successful save releases the caller's lock" do
    take "tab1"
    assert_broadcast_on(PresenceChannel.stream(@race), unlocked: "tab1") { paint "tab1" }
    assert_response :no_content
    take "tab2"
    assert_response :no_content
  end

  private

  def take(tab) = post race_edit_lock_url(@race), headers: { "X-Presence-Id" => tab }

  def paint(tab)
    post paint_race_driver_availabilities_url(@race), as: :json, headers: { "X-Presence-Id" => tab }.compact,
         params: { driver_id: drivers(:one).id, status: "open", to: "2026-09-19T08:00:00Z" }
  end
end
