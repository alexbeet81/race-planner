# Presence: who has the Race open, and which Stint row a teammate just changed. Stateless on the server: a page
# announces itself when it subscribes, the pages already open answer once with "here", and leaving says "left".
# Only the Race Link names the stream (ADR 0001). The page sends its Who are you Driver: a choice, not authentication.
class PresenceChannel < ActionCable::Channel::Base
  def subscribed
    @race = Race.find_by(token: params[:race])
    return reject unless @race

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

  def self.stream(race) = "presence:#{race.token}"
  def self.broadcast(race, message) = ActionCable.server.broadcast(stream(race), message)

  private

  def announce(type)
    driver = @race.drivers.find_by(id: params[:driver])
    self.class.broadcast(@race, type => { id: params[:id], driver_id: driver&.id, name: driver&.name || "Just looking",
                                          colour: driver&.colour, doing: params[:doing].to_s.first(40) })
  end
end
