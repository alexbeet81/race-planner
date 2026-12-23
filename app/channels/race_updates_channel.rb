# A Race's live refresh. The signed stream name carries the unlock key (Race#live_stream), so a name from before a
# password change is refused.
class RaceUpdatesChannel < Turbo::StreamsChannel
  def subscribed
    name = verified_stream_name_from_params.to_s
    race = Race.find_by(token: name.split(":").first)
    race && name == race.live_stream ? super : reject
  end
end
