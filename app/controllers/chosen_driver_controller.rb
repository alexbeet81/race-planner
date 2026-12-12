class ChosenDriverController < ApplicationController
  def update
    race = Race.find_by!(token: params[:race_id])
    remember_chosen_driver(race, race.drivers.find_by(id: params[:driver_id]))
    redirect_back_or_to race_stints_path(race), status: :see_other
  end
end
