class TimeOfDayPeriodsController < ApplicationController
  before_action :set_race
  before_action :set_period, only: %i[update destroy]

  def create
    save_and_return @race.time_of_day_periods.build(period_params), "Period added."
  end

  def update
    if @period.update(period_params)
      redirect_to edit_race_path(@race), status: :see_other
    else
      # Autosave shows this next to the field, keeping what was typed (plain text: Turbo renders nothing over the page).
      render plain: @period.errors.full_messages.to_sentence, status: :unprocessable_entity
    end
  end

  def destroy
    # Every Time of Day must fall in some period, so the last one stays.
    if @race.time_of_day_periods.count == 1
      redirect_to edit_race_path(@race), alert: "A race needs at least one Time-of-Day Period.", status: :see_other
    elsif @period.destroy
      redirect_to edit_race_path(@race), notice: "Period removed.", status: :see_other
    else
      redirect_to edit_race_path(@race), alert: @period.errors.full_messages.to_sentence, status: :see_other
    end
  end

  private

  def save_and_return(period, notice)
    if period.save
      redirect_to edit_race_path(@race), notice:, status: :see_other
    else
      redirect_to edit_race_path(@race), alert: period.errors.full_messages.to_sentence, status: :see_other
    end
  end

  def set_race
    @race = Race.find_by!(token: params[:race_id])
    remember_race(@race)
  end

  def set_period
    @period = @race.time_of_day_periods.find_by!(token: params[:id])
  end

  def period_params
    params.expect(time_of_day_period: [ :name, :start_time_of_day, :percent_slower ])
  end
end
