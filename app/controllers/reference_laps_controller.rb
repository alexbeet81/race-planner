class ReferenceLapsController < ApplicationController
  before_action :set_race_and_driver

  # Saves the Driver's whole Lap Time grid: lap_times[<period id>][standard|fuel_save] = "1:58.8" or blank.
  def update
    @typed = params.permit(lap_times: {}).fetch(:lap_times, {}).to_h
    cells = @race.time_of_day_periods.filter_map { |period| [ period, @typed[period.id.to_s] ] if @typed[period.id.to_s].is_a?(Hash) }.to_h
    @errors = @driver.enter_reference_laps(cells)

    if @errors.empty?
      redirect_to race_driver_path(@race, @driver), notice: "Lap times saved.", status: :see_other
    else
      render "drivers/show", status: :unprocessable_entity
    end
  end

  private

  def set_race_and_driver
    @race = Race.find_by!(token: params[:race_id])
    remember_race(@race)
    @driver = @race.drivers.find(params[:driver_id])
  end
end
