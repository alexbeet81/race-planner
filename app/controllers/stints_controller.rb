class StintsController < ApplicationController
  before_action :set_stint, only: %i[ show edit update destroy ]

  # GET /stints or /stints.json
  def index
    @stints = Stint.all
  end

  # GET /stints/1 or /stints/1.json
  def show
  end

  # GET /stints/new
  def new
    race_id = params[:stint]&.[](:race_id)
    @stint = Stint.new(race_id: race_id)
    @drivers = race_id ? Race.find(race_id).drivers.order(:name) : Driver.none
  end

  # GET /stints/1/edit
  def edit
    @drivers = @stint.race.drivers.order(:name)
  end

  # POST /stints or /stints.json
  def create
    @stint = Stint.new(stint_params)

    respond_to do |format|
      if @stint.save
        format.html { redirect_to race_path(@stint.race), notice: "Stint was successfully created." }
        format.json { render :show, status: :created, location: @stint }
      else
        @drivers = @stint.race_id ? Race.find(@stint.race_id).drivers.order(:name) : Driver.none
        format.html { render :new, status: :unprocessable_entity }
        format.json { render json: @stint.errors, status: :unprocessable_entity }
      end
    end
  end

  # PATCH/PUT /stints/1 or /stints/1.json
  def update
    respond_to do |format|
      if @stint.update(stint_params)
        format.html { redirect_to race_path(@stint.race), notice: "Stint was successfully updated.", status: :see_other }
        format.json { render :show, status: :ok, location: @stint }
      else
        @drivers = @stint.race.drivers.order(:name)
        format.html { render :edit, status: :unprocessable_entity }
        format.json { render json: @stint.errors, status: :unprocessable_entity }
      end
    end
  end

  # DELETE /stints/1 or /stints/1.json
  def destroy
    @race = @stint.race
    @stint.destroy!

    respond_to do |format|
      format.html { redirect_to race_path(@race), notice: "Stint was successfully removed.", status: :see_other }
      format.json { head :no_content }
    end
  end

  private
    # Use callbacks to share common setup or constraints between actions.
    def set_stint
      @stint = Stint.find(params.expect(:id))
    end

    # Only allow a list of trusted parameters through.
    def stint_params
      params.expect(stint: [ :number, :driver_id, :race_id, :start_at, :end_at, :ingame_start_at, :ingame_end_at, :calculated_laps, :actual_laps, :ideal_in_lap, :actual_in_lap ])
    end
end
