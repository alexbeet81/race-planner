# The Availability grid: one 30-minute Real Time slot per cell, from the Green Flag to the flag, per Driver.
# Anyone with the Race Link can set any Driver's slots.
class DriverAvailabilitiesController < ApplicationController
  before_action :set_race

  def index
    @drivers = @race.drivers.order(:name)
    @slot_map = DriverAvailability.by_slot(@race.driver_availabilities)
    @slots = DriverAvailability.slots(@race.green_flag_at, @race.chequered_flag_at)
    @assigned_stints = @race.stints.assigned.count
    @schedule = Schedule.for(@race)
    @editing = @drivers.find { it.id.to_s == params[:driver_id] } || you || @drivers.first
    @status = params[:status].presence_in(DriverAvailability::PAINT_STATUSES) || "open"
  end

  # Cycles a slot: unassigned → open → tentative → blocked → unassigned (no entry).
  def toggle_slot
    driver     = @race.drivers.find(params[:driver_id])
    slot_start = Time.zone.parse(params[:slot_start])
    slot_end   = slot_start + DriverAvailability::SLOT

    existing = DriverAvailability.find_by(
      driver: driver, race: @race,
      window_start_at: slot_start, window_end_at: slot_end
    )

    if existing.nil?
      availability = DriverAvailability.create!(
        driver: driver, race: @race,
        window_start_at: slot_start, window_end_at: slot_end, status: :open
      )
    elsif existing.open?
      existing.update!(status: :tentative)
      availability = existing
    elsif existing.tentative?
      existing.update!(status: :blocked)
      availability = existing
    else
      existing.destroy!
      availability = nil
    end

    respond_to do |format|
      format.turbo_stream {
        render turbo_stream: turbo_stream.replace(
          "slot_#{driver.id}_#{slot_start.to_i}",
          partial: "driver_availabilities/slot",
          locals: { driver: driver, race: @race, slot_start: slot_start, availability: availability }
        )
      }
      format.html { redirect_to race_driver_availabilities_path(@race), status: :see_other }
    end
  end

  # Sets one status ("clear" removes) on every slot from one tapped slot to another, either way round.
  # A single tap sends only `to`.
  def paint
    return head :unprocessable_entity unless params[:status].in?(DriverAvailability::PAINT_STATUSES)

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
    @race.refresh_open_pages # delete_all and insert_all skip the after_commit refresh

    redirect_to race_driver_availabilities_path(@race, driver_id: driver.id, status: params[:status]), status: :see_other
  end

  private

  def set_race
    @race = Race.find_by!(token: params[:race_id])
    remember_race(@race)
  end
end
