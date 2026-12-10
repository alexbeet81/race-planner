require "test_helper"

class PresenceChannelTest < ActionCable::Channel::TestCase
  setup { @race = races(:one) }

  test "joining announces this browser's Driver to the Race's stream" do
    assert_broadcast_on("presence:#{@race.token}", joined: { id: "tab1", driver_id: drivers(:one).id, name: "Alex",
                                                             colour: "#f59e0b", doing: "Stints" }) do
      subscribe race: @race.token, id: "tab1", doing: "Stints", driver: drivers(:one).id
    end
    assert_has_stream "presence:#{@race.token}"
  end

  test "just looking is anonymous, and leaving says so" do
    subscribe race: @race.token, id: "tab2", doing: "Drivers", driver: drivers(:two).id # another Race's Driver
    assert_broadcast_on("presence:#{@race.token}", left: "tab2") { unsubscribe }
  end

  test "an unknown Race is rejected" do
    subscribe race: "nope", id: "tab3"
    assert subscription.rejected?
  end
end
