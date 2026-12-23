# Stateless presence: a page announces itself, open pages answer "here", leaving says "left".
# Race#live_stream names the stream; the You Driver is a choice, not authentication (ADR 0001).
class PresenceChannel < ActionCable::Channel::Base
  def subscribed
    race = Race.find_by(token: params[:race])
    return reject unless race&.unlocked_by?(params[:key])

    @race = race # only once let in: a rejected subscription still runs `unsubscribed`
    stream_from self.class.stream(@race)
    announce "joined"
  end

  def here = announce("here")

  def unsubscribed
    return unless @race

    self.class.broadcast(@race, left: params[:id])
    id = params[:id].to_s
    ReleaseEditLockJob.set(wait: 3.seconds).perform_later(@race, id, Time.current) if EditLock.exists?(race: @race, holder: id)
  end

  # A Stint row someone changed. `from` is their page's presence id, so their own page doesn't flash.
  def self.changed(race, row:, by:, from:)
    broadcast(race, changed: row, by: by&.name || "A teammate", from:)
  end

  def self.stream(race) = "presence:#{race.live_stream}"
  def self.broadcast(race, message) = ActionCable.server.broadcast(stream(race), message)

  private

  def announce(type)
    driver = @race.drivers.find_by(token: params[:driver].to_s)
    self.class.broadcast(@race, type => { id: params[:id], driver: driver&.token, name: driver&.name || "Just looking",
                                          colour: driver&.colour, doing: params[:doing].to_s.first(40) })
  end
end
