# The Availability grid: one 30-minute Real Time slot per cell, from the Green Flag to the flag, per Driver.
# Anyone with the Race Link can set any Driver's slots.
class DriverAvailabilitiesController < ApplicationController
  before_action :set_race

  def index
    @drivers = @race.drivers.order(:name)
    @slot_map = @race.driver_availabilities.index_by { [ it.driver_id, it.window_start_at.to_i ] }
    finish = RacePlan.for(@race).finish_at
    first = @race.green_flag_at.to_i - @race.green_flag_at.to_i % RacePlan::SLOT
    @slots = (first...finish.to_i).step(RacePlan::SLOT).map { Time.zone.at(it) }
  end

  # Cycles a slot: unassigned → open → tentative → blocked → unassigned (no entry).
  def toggle_slot
    driver     = @race.drivers.find(params[:driver_id])
    slot_start = Time.zone.parse(params[:slot_start])
    slot_end   = slot_start + RacePlan::SLOT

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

  private

  def set_race
    @race = Race.find_by!(token: params[:race_id])
    remember_race(@race)
  end
end
