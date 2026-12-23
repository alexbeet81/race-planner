# Everything Availability Lanes shows, for the desktop and phone layouts alike: worked out from the Race, You,
# and the choices the page keeps in its URL (driver_id, status, edit, tool, clock).
class AvailabilityLanes
  attr_reader :race

  def initialize(race, chosen_driver:, params:)
    @race, @chosen_driver, @params = race, chosen_driver, params
  end

  def drivers = @drivers ||= race.drivers.order(:name).partition { it == @chosen_driver }.flatten # your lane first
  def slots = @slots ||= DriverAvailability.slots(race.green_flag_at, race.chequered_flag_at)
  def slot_map = @slot_map ||= DriverAvailability.by_slot(race.driver_availabilities)
  def schedule = @schedule ||= Schedule.for(race)
  def assigned_stints = schedule.stints.count(&:driver) # not rows past the flag, which no lane shows
  def lock_holder = EditLock.fresh.find_by(race:)&.holder # the lanes dim unless it's this tab

  # The phone's Driver to edit, and the status it sets.
  def editing = drivers.find { it.token == @params[:driver_id] } || @chosen_driver || drivers.first
  def status = @params[:status].presence_in(DriverAvailability::SLOT_STATUSES) || "open"

  # The desktop's mode, the status it sets, and its clock: Real Time (UTC) unless You picked "local".
  def editing_stints? = @params[:edit] == "stints"
  def tool = @params[:tool].presence_in(DriverAvailability::SLOT_STATUSES) || "open"
  def clock = (@params[:clock].presence_in(%w[local]) if @chosen_driver)
end
