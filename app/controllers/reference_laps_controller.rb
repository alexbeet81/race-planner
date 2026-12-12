class ReferenceLapsController < ApplicationController
  before_action :set_race_and_driver

  # Saves the cells sent (autosave sends one): lap_times[<period token>][standard|fuel_save] = "1:58.8" or blank.
  def update
    typed = params.permit(lap_times: {}).fetch(:lap_times, {}).to_h
    cells = @race.time_of_day_periods.filter_map { |period| [ period, typed[period.token] ] if typed[period.token].is_a?(Hash) }.to_h
    errors = @driver.enter_reference_laps(cells)

    if errors.empty?
      redirect_to race_driver_path(@race, @driver), status: :see_other
    else
      # Autosave shows this next to the field, keeping what was typed.
      render plain: errors.to_sentence, status: :unprocessable_entity
    end
  end

  private

  def set_race_and_driver
    @race = Race.find_by!(token: params[:race_id])
    remember_race(@race)
    @driver = @race.drivers.find_by!(token: params[:driver_id])
  end
end
