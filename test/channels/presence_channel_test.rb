require "test_helper"

class PresenceChannelTest < ActionCable::Channel::TestCase
  include ActiveJob::TestHelper

  setup { @race = races(:one) }

  test "joining announces this browser's Driver to the Race's stream" do
    assert_broadcast_on("presence:#{@race.token}", joined: { id: "tab1", driver: drivers(:one).token, name: "Alex",
                                                             colour: "#f472b6", doing: "Stints" }) do
      subscribe race: @race.token, id: "tab1", doing: "Stints", driver: drivers(:one).token
    end
    assert_has_stream "presence:#{@race.token}"
  end

  test "just looking is anonymous, and leaving says so" do
    subscribe race: @race.token, id: "tab2", doing: "Drivers", driver: drivers(:two).token # another Race's Driver
    assert_broadcast_on("presence:#{@race.token}", left: "tab2") { unsubscribe }
  end

  test "a tab's lock is released about 3 s after it disconnects" do
    EditLock.take(@race, "tab1")
    subscribe race: @race.token, id: "tab1"
    unsubscribe
    assert_enqueued_jobs 1, only: ReleaseEditLockJob
    travel 3.seconds
    assert_broadcast_on("presence:#{@race.token}", unlocked: "tab1") { perform_enqueued_jobs }
    assert_not EditLock.exists?(race: @race)
  end

  test "a lock used again after the disconnect (a reload) is kept" do
    EditLock.take(@race, "tab1")
    subscribe race: @race.token, id: "tab1"
    unsubscribe
    travel 1.second
    EditLock.keep(@race, "tab1")
    travel 2.seconds
    assert_no_broadcasts("presence:#{@race.token}") { perform_enqueued_jobs }
    assert EditLock.exists?(race: @race, holder: "tab1")
  end

  test "a protected Race takes only browsers that unlocked it, and stops talking to earlier connections" do
    @race.change_password("k7mqx4tp")
    [ {}, { key: "wrong" }, { key: "" } ].each do |params|
      subscribe race: @race.token, id: "tab1", **params
      assert subscription.rejected?
    end

    subscribe race: @race.token, id: "tab1", key: @race.unlock_key
    assert subscription.confirmed?
    assert_no_broadcasts("presence:#{@race.token}") { PresenceChannel.changed(@race, row: "stint_1", by: nil, from: "tab1") }
  end

  test "a refused browser can't remove a teammate or release their edit lock" do
    @race.change_password("k7mqx4tp")
    EditLock.take(@race, "tab1")

    assert_no_broadcasts(PresenceChannel.stream(@race)) do
      assert_no_enqueued_jobs { subscribe race: @race.token, id: "tab1" }
    end
    assert subscription.rejected?
  end

  test "an unknown Race is rejected" do
    subscribe race: "nope", id: "tab3"
    assert subscription.rejected?
  end
end
