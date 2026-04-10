class DriverAvailabilitiesController < ApplicationController
  before_action :set_driver_availability, only: %i[ show edit update destroy ]

  # GET /driver_availabilities or /driver_availabilities.json
  def index
    @driver_availabilities = DriverAvailability.all
  end

  # GET /driver_availabilities/1 or /driver_availabilities/1.json
  def show
  end

  # GET /driver_availabilities/new
  def new
    race_id = params[:driver_availability]&.[](:race_id)
    driver_id = params[:driver_availability]&.[](:driver_id)
    @driver_availability = DriverAvailability.new(race_id: race_id, driver_id: driver_id)
    @drivers = race_id ? Race.find(race_id).drivers.order(:name) : Driver.none
  end

  # GET /driver_availabilities/1/edit
  def edit
    @drivers = @driver_availability.race.drivers.order(:name)
  end

  # POST /driver_availabilities or /driver_availabilities.json
  def create
    @driver_availability = DriverAvailability.new(driver_availability_params)

    respond_to do |format|
      if @driver_availability.save
        format.html { redirect_to race_path(@driver_availability.race), notice: "Availability was successfully created." }
        format.json { render :show, status: :created, location: @driver_availability }
      else
        @drivers = @driver_availability.race_id ? Race.find(@driver_availability.race_id).drivers.order(:name) : Driver.none
        format.html { render :new, status: :unprocessable_entity }
        format.json { render json: @driver_availability.errors, status: :unprocessable_entity }
      end
    end
  end

  # PATCH/PUT /driver_availabilities/1 or /driver_availabilities/1.json
  def update
    respond_to do |format|
      if @driver_availability.update(driver_availability_params)
        format.html { redirect_to race_path(@driver_availability.race), notice: "Availability was successfully updated.", status: :see_other }
        format.json { render :show, status: :ok, location: @driver_availability }
      else
        @drivers = @driver_availability.race.drivers.order(:name)
        format.html { render :edit, status: :unprocessable_entity }
        format.json { render json: @driver_availability.errors, status: :unprocessable_entity }
      end
    end
  end

  # DELETE /driver_availabilities/1 or /driver_availabilities/1.json
  def destroy
    @race = @driver_availability.race
    @driver_availability.destroy!

    respond_to do |format|
      format.html { redirect_to race_path(@race), notice: "Availability was successfully removed.", status: :see_other }
      format.json { head :no_content }
    end
  end

  private
    # Use callbacks to share common setup or constraints between actions.
    def set_driver_availability
      @driver_availability = DriverAvailability.find(params.expect(:id))
    end

    # Only allow a list of trusted parameters through.
    def driver_availability_params
      params.expect(driver_availability: [ :status, :driver_id, :race_id, :window_start_at, :window_end_at ])
    end
end
