class RacesController < ApplicationController
  # The New Race wizard's steps. Nothing is saved until Create Race: every answer travels in the form.
  WIZARD_STEPS = %w[event slot car_class drivers stints review].freeze
  # Picking one of these on a card moves the wizard on to the given step.
  WIZARD_PICKS = { "preset" => "slot", "slot" => "car_class", "car_class" => "car_class", "stints_per_turn" => "review" }.freeze
  CAR_CLASS_FIGURES = %w[fuel_tank fuel_per_lap pit_stop_seconds typical_lap].freeze

  before_action :set_race, only: %i[show edit update copy destroy share]
  before_action -> { remember_race(@race) }, only: %i[show edit update share]

  def index
  end

  def show
    redirect_to race_stints_path(@race), status: :moved_permanently
  end

  def new
    @answers = wizard_answers
    @step = params[:step].presence_in(WIZARD_STEPS) || "event"
    apply_wizard_pick
    @answers[:drivers] << {} if params[:add_driver]
    @answers[:drivers].delete_at(params[:remove_driver].to_i) if params[:remove_driver]
    if @step == "review"
      new_race = NewRaceForm.new(**new_race_answers)
      @schedule = new_race.schedule
      @error = new_race.error
    end
  end

  def edit
  end

  def create
    @answers = wizard_answers
    @race = NewRaceForm.new(**new_race_answers).save
    if @race.persisted?
      remember_race(@race)
      redirect_to share_race_path(@race), status: :see_other
    else
      @step = "review"
      @error = @race.errors.full_messages.to_sentence
      render :new, status: :unprocessable_entity
    end
  end

  # The wizard's last step: the new Race's Link to send to the team.
  def share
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

  # Removes the Race from this browser's Remembered Races only; its Share Link still works.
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

  def wizard_answers
    answers = params.fetch(:wizard, {}).permit(:preset, :slot, :name, :session_start, :green_flag_at, :hours, :time_of_day,
                                               :car_class, :stints_per_turn, *CAR_CLASS_FIGURES,
                                               drivers: %i[name time_zone typical_lap]).to_h
    answers[:drivers] = answers.fetch(:drivers, {}).values.presence || [ {} ]
    answers[:stints_per_turn] ||= "2"
    answers
  end

  def apply_wizard_pick
    key, value = params.fetch(:pick, {}).permit(*WIZARD_PICKS.keys).to_h.first
    return unless key

    @answers.except!(*CAR_CLASS_FIGURES) if key.in?(%w[preset car_class]) && @answers[key] != value
    @answers.except!(:slot, :car_class) if key == "preset" && @answers[key] != value
    @answers[key] = value
    @step = WIZARD_PICKS[key]
  end

  # The answers as NewRaceForm takes them: "custom" is no Preset, and Driver rows left without a name are dropped.
  def new_race_answers
    @answers.symbolize_keys.merge(preset: (@answers[:preset] unless @answers[:preset] == "custom"), car_class: @answers[:car_class],
                                  drivers: @answers[:drivers].select { it[:name].present? })
  end

  def race_params
    params.expect(race: [ :name, :session_start_date, :session_start_time, :green_flag_date, :green_flag_time,
                          :race_duration_hours, :race_duration_minutes, :green_flag_time_of_day,
                          :fuel_tank, :fuel_per_lap, :fuel_save_fuel_per_lap, :fuel_save_percent_slower,
                          :pit_stop_time_minutes, :pit_stop_time_seconds, :tyre_change_time_minutes, :tyre_change_time_seconds ])
  end
end
