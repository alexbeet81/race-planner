class RacesController < ApplicationController
  before_action :set_race, only: %i[show edit update copy destroy]
  before_action -> { remember_race(@race) }, only: %i[show edit update]

  def index
  end

  def show
    redirect_to race_stints_path(@race), status: :moved_permanently
  end

  def new
    @race = Race.new
  end

  def edit
  end

  def create
    @race = Race.new(race_params)

    respond_to do |format|
      if @race.save
        remember_race(@race)
        format.html { redirect_to race_stints_path(@race), notice: "Race was successfully created." }
        format.json { render :show, status: :created, location: @race }
      else
        format.html { render :new, status: :unprocessable_entity }
        format.json { render json: @race.errors, status: :unprocessable_entity }
      end
    end
  end

  def update
    respond_to do |format|
      if @race.update(race_params)
        format.html { redirect_to edit_race_path(@race), status: :see_other }
        format.json { render :show, status: :ok, location: @race }
      else
        # Autosave shows this next to the field, keeping what was typed. Plain text, or Turbo renders it as the page.
        format.html { render plain: @race.errors.full_messages.to_sentence, content_type: "text/plain", status: :unprocessable_entity }
        format.json { render json: @race.errors, status: :unprocessable_entity }
      end
    end
  end

  # Removes the Race from this browser's Remembered Races only; its Race Link still works.
  def forget
    forget_race(params[:id])
    redirect_to root_path, status: :see_other
  end

  def copy
    new_race = @race.copy(name: params[:name], start_date: params[:start_date])
    if new_race.persisted?
      remember_race(new_race)
      redirect_to race_stints_path(new_race), notice: "Race copied.", status: :see_other
    else
      redirect_to race_stints_path(@race), alert: "Couldn't copy: #{new_race.errors.full_messages.to_sentence}", status: :see_other
    end
  end

  def destroy
    unless @race.deletion_confirmed_by?(params[:confirm_name])
      message = "The name didn't match, so the race wasn't deleted."
      return respond_to do |format|
        format.html { redirect_to race_stints_path(@race), alert: message, status: :see_other }
        format.json { render json: { confirm_name: [ message ] }, status: :unprocessable_entity }
      end
    end

    @race.destroy!
    forget_race(@race.token)

    respond_to do |format|
      format.html { redirect_to races_path, notice: "Race was successfully destroyed.", status: :see_other }
      format.json { head :no_content }
    end
  end

  private

  def set_race
    @race = Race.find_by!(token: params.expect(:id))
  end

  def race_params
    params.expect(race: [ :name, :session_start_date, :session_start_time, :green_flag_date, :green_flag_time,
                          :race_duration_hours, :race_duration_minutes, :green_flag_time_of_day,
                          :fuel_tank, :fuel_per_lap, :fuel_save_fuel_per_lap, :fuel_save_percent_slower,
                          :pit_stop_time_minutes, :pit_stop_time_seconds, :tyre_change_time_minutes, :tyre_change_time_seconds ])
  end
end
