class StintsController < ApplicationController
  before_action :set_race

  def index
    @schedule = Schedule.for(@race)
  end

  # Stints are addressed by number: one the team hasn't touched yet gets its row on first save.
  def update
    stint = @race.stints.find_or_initialize_by(number: params[:id])
    if stint.update(stint_params)
      redirect_to race_stints_path(@race), notice: "Stint #{stint.number} saved.", status: :see_other
    else
      redirect_to race_stints_path(@race), alert: stint.errors.full_messages.to_sentence, status: :see_other
    end
  end

  private

  def set_race
    @race = Race.find_by!(token: params[:race_id])
    remember_race(@race)
  end

  def stint_params
    params.expect(stint: [ :driver_id, :fuel_mode, :change_tyres, :pace_adjustment,
                           :actual_end_date, :actual_end_time, :actual_laps, :actual_in_lap ])
  end
end
