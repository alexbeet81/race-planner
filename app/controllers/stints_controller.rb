class StintsController < ApplicationController
  before_action :set_race,  only: %i[index new create]
  before_action :set_stint, only: %i[show edit update destroy]

  def index
    @stints = @race.stints.includes(:driver).order(:number)
  end

  def show
  end

  def new
    @stint = @race.stints.build
    @drivers = @race.drivers.order(:name)
  end

  def edit
    @race = @stint.race
    @drivers = @race.drivers.order(:name)
  end

  def create
    @stint = @race.stints.build(stint_params)

    respond_to do |format|
      if @stint.save
        format.html { redirect_to race_stints_path(@race), notice: "Stint was successfully created." }
        format.json { render :show, status: :created, location: @stint }
      else
        @drivers = @race.drivers.order(:name)
        format.html { render :new, status: :unprocessable_entity }
        format.json { render json: @stint.errors, status: :unprocessable_entity }
      end
    end
  end

  def update
    @race = @stint.race

    respond_to do |format|
      if @stint.update(stint_params)
        format.html { redirect_to race_stints_path(@race), notice: "Stint was successfully updated.", status: :see_other }
        format.json { render :show, status: :ok, location: @stint }
      else
        @drivers = @race.drivers.order(:name)
        format.html { render :edit, status: :unprocessable_entity }
        format.json { render json: @stint.errors, status: :unprocessable_entity }
      end
    end
  end

  def destroy
    @race = @stint.race
    @stint.destroy!

    respond_to do |format|
      format.html { redirect_to race_stints_path(@race), notice: "Stint was successfully removed.", status: :see_other }
      format.json { head :no_content }
    end
  end

  private

  def set_race
    @race = Race.find(params[:race_id])
  end

  def set_stint
    @stint = Stint.find(params[:id])
  end

  def stint_params
    params.expect(stint: [ :number, :driver_id, :start_at, :end_at, :ingame_start_at, :ingame_end_at, :calculated_laps, :actual_laps, :ideal_in_lap, :actual_in_lap ])
  end
end
