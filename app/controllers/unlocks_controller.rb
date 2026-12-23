# The locked-out prompt's form: the Race Password, entered once per browser.
class UnlocksController < ApplicationController
  skip_before_action :require_unlocked_race
  before_action { @race = Race.find_by!(token: params[:race_id]) }
  # Per Race, whoever is asking: guessing from many addresses is slowed down too.
  rate_limit to: 10, within: 1.minute, by: -> { params[:race_id] },
             with: -> { render_locked_prompt :too_many_requests, error: t("unlocks.new.too_many_tries") }

  def create
    if @race.password.nil? || @race.password_matches?(params[:password])
      unlock_race(@race)
      remember_race(@race)
      redirect_to race_stints_path(@race), status: :see_other
    else
      render_locked_prompt :unprocessable_entity, error: t("unlocks.new.wrong_password")
    end
  end
end
