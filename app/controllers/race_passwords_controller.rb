# The Race Password, managed from the Share modal by anyone inside the Race.
class RacePasswordsController < ApplicationController
  before_action { @race = Race.find_by!(token: params[:race_id]) }

  # "Make a new password".
  def create
    change_password Race.generate_password
  end

  # "Who can open it". Already protected stays as it is, so two teammates turning it on don't lock each other out.
  def update
    if params[:protected] == "1"
      change_password(@race.password || Race.generate_password)
    else
      change_password nil
    end
  end

  private

  def change_password(password)
    @race.change_password(password)
    unlock_race(@race)
    redirect_back_or_to race_stints_path(@race), status: :see_other
  end
end
