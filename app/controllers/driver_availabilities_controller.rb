# Availability lanes: one 30-minute Real Time slot per cell, from the Green Flag to the flag, per Driver.
# Anyone with the Race Link can set any Driver's slots.
class DriverAvailabilitiesController < ApplicationController
  before_action :set_race

  def index
    @drivers = @race.drivers.order(:name).partition { it == you }.flatten # your lane first
    @slot_map = DriverAvailability.by_slot(@race.driver_availabilities)
    @slots = DriverAvailability.slots(@race.green_flag_at, @race.chequered_flag_at)
    @assigned_stints = @race.stints.assigned.count
    @schedule = Schedule.for(@race)
    @editing = @drivers.find { it.id.to_s == params[:driver_id] } || you || @drivers.first
    @status = params[:status].presence_in(DriverAvailability::PAINT_STATUSES) || "open" # the phone's paint status
    @tool = params[:tool].presence_in(DriverAvailability::LANE_TOOLS) || "stints" # the desktop's tool
    @lock_holder = EditLock.fresh.find_by(race: @race)&.holder # the lanes dim unless it's this tab
    @clock = params[:clock].presence_in(%w[local]) if you # Real Time (UTC) unless "local"
  end

  # Sets one status ("clear" removes) on every slot from one tapped slot to another, either way round.
  # A single tap sends only `to`.
  # The desktop lanes ask for JSON and get no content back; other tabs catch up through the live refresh.
  def paint
    return head :unprocessable_entity unless params[:status].in?(DriverAvailability::PAINT_STATUSES)
    return head :conflict if EditLock.held_by_other?(@race, presence_id)

    driver = @race.drivers.find(params[:driver_id])
    from, to = [ params[:from].presence || params[:to], params[:to] ].map { Time.zone.parse(it) }.minmax
    slots = DriverAvailability.slots(from, to + DriverAvailability::SLOT)
    status = DriverAvailability.statuses[params[:status]] # nil for "clear"

    DriverAvailability.transaction do
      @race.driver_availabilities.where(driver:, window_start_at: slots.first..slots.last).delete_all
      if status
        rows = slots.map do |slot|
          { driver_id: driver.id, race_id: @race.id, status:, window_start_at: slot, window_end_at: slot + DriverAvailability::SLOT }
        end
        DriverAvailability.insert_all!(rows)
      end
    end
    EditLock.release(@race, presence_id)
    @race.refresh_open_pages # delete_all and insert_all skip the after_commit refresh

    respond_to do |format|
      format.html { redirect_to race_driver_availabilities_path(@race, driver_id: driver.id, status: params[:status], clock: params[:clock].presence), status: :see_other } # the phone
      format.json { head :no_content } # the desktop lanes have already drawn it
    end
  end

  private

  def set_race
    @race = Race.find_by!(token: params[:race_id])
    remember_race(@race)
  end
end
