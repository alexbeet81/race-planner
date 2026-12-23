require "test_helper"
require "turbo/broadcastable/test_helper"

class RaceUpdatesChannelTest < ActionCable::Channel::TestCase
  include Turbo::Broadcastable::TestHelper

  setup do
    @race = races(:one)
    @link_only = signed_name # from a page opened before the Race was protected
    @race.change_password("k7mqx4tp")
  end

  test "a page inside a protected Race hears its refreshes; one from before the password doesn't" do
    subscribe signed_stream_name: signed_name
    assert subscription.confirmed?
    assert_has_stream @race.live_stream

    subscribe signed_stream_name: @link_only
    assert subscription.rejected?
    assert_no_broadcasts(@race.token) { @race.update!(name: "Renamed") }
  end

  test "a new password locks out the old one's pages, after telling them to refresh" do
    old, old_stream = signed_name, @race.live_stream
    assert_turbo_stream_broadcasts(old_stream, count: 1) { @race.change_password("abcdefgh") }

    subscribe signed_stream_name: old
    assert subscription.rejected?
  end

  test "an unsigned name is rejected" do
    subscribe signed_stream_name: @race.live_stream
    assert subscription.rejected?
  end

  private

  def signed_name = Turbo::StreamsChannel.signed_stream_name(@race.live_stream)
end
