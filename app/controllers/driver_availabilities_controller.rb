# Availability lanes: one 30-minute Real Time slot per cell, from the Green Flag to the flag, per Driver.
# Anyone with the Share Link can set any Driver's slots.
class DriverAvailabilitiesController < ApplicationController
  before_action :set_race

  def index
    @lanes = AvailabilityLanes.new(@race, chosen_driver:, params:)
  end

  # One status ("clear" removes) from `from` to `to`, either way round; a single tap sends only `to`.
  # JSON callers get no content: other tabs catch up through the live refresh.
  def create
    return head :unprocessable_entity unless params[:status].in?(DriverAvailability::SLOT_STATUSES)
    return head :conflict if EditLock.held_by_other?(@race, presence_id)

    driver = @race.drivers.find_by!(token: params[:driver].to_s)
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
      format.html { redirect_to race_driver_availabilities_path(@race, driver_id: driver.token, status: params[:status], clock: params[:clock].presence), status: :see_other } # the phone
      format.json { head :no_content } # the desktop lanes have already drawn it
    end
  end

  private

  def set_race
    @race = Race.find_by!(token: params[:race_id])
    remember_race(@race)
  end
end
