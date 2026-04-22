class RacesController < ApplicationController
  before_action :set_race, only: %i[show edit update destroy]

  def index
    @races = Race.order(created_at: :desc)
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
        format.html { redirect_to race_stints_path(@race), notice: "Race was successfully updated.", status: :see_other }
        format.json { render :show, status: :ok, location: @race }
      else
        format.html { render :edit, status: :unprocessable_entity }
        format.json { render json: @race.errors, status: :unprocessable_entity }
      end
    end
  end

  def destroy
    @race.destroy!

    respond_to do |format|
      format.html { redirect_to races_path, notice: "Race was successfully destroyed.", status: :see_other }
      format.json { head :no_content }
    end
  end

  private

  def set_race
    @race = Race.find(params.expect(:id))
  end

  def race_params
    params.expect(race: [ :name, :race_duration, :session_start, :ingame_start, :green_flag_offset, :fuel_tank, :average_lap_time ])
  end
end
