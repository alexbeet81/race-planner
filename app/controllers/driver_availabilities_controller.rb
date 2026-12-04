class DriverAvailabilitiesController < ApplicationController
  before_action :set_race,                 only: %i[index new create toggle_slot]
  before_action :set_driver_availability,  only: %i[show edit update destroy]

  def index
    @driver_availabilities = @race.driver_availabilities.includes(:driver).order(:window_start_at)
    @drivers = @race.drivers.order(:name)

    if @race.session_start && @race.race_duration
      race_end = @race.session_start + @race.race_duration
      @slots = []
      slot = @race.session_start
      while slot < race_end
        @slots << slot
        slot += 30.minutes
      end
      @slot_map = @driver_availabilities.each_with_object({}) do |da, h|
        h[[ da.driver_id, da.window_start_at.to_i ]] = da
      end
    end
  end

  def show
  end

  def new
    @driver_availability = @race.driver_availabilities.build
    @drivers = @race.drivers.order(:name)
  end

  def edit
    @race = @driver_availability.race
    @drivers = @race.drivers.order(:name)
  end

  def create
    @driver_availability = @race.driver_availabilities.build(driver_availability_params)

    respond_to do |format|
      if @driver_availability.save
        format.html { redirect_to race_driver_availabilities_path(@race), notice: "Availability was successfully created." }
        format.json { render :show, status: :created, location: @driver_availability }
      else
        @drivers = @race.drivers.order(:name)
        format.html { render :new, status: :unprocessable_entity }
        format.json { render json: @driver_availability.errors, status: :unprocessable_entity }
      end
    end
  end

  def update
    @race = @driver_availability.race

    respond_to do |format|
      if @driver_availability.update(driver_availability_params)
        format.html { redirect_to race_driver_availabilities_path(@race), notice: "Availability was successfully updated.", status: :see_other }
        format.json { render :show, status: :ok, location: @driver_availability }
      else
        @drivers = @race.drivers.order(:name)
        format.html { render :edit, status: :unprocessable_entity }
        format.json { render json: @driver_availability.errors, status: :unprocessable_entity }
      end
    end
  end

  def destroy
    @race = @driver_availability.race
    @driver_availability.destroy!

    respond_to do |format|
      format.html { redirect_to race_driver_availabilities_path(@race), notice: "Availability was successfully removed.", status: :see_other }
      format.json { head :no_content }
    end
  end

  def toggle_slot
    driver     = @race.drivers.find(params[:driver_id])
    slot_start = Time.zone.parse(params[:slot_start])
    slot_end   = slot_start + 30.minutes

    existing = DriverAvailability.find_by(
      driver: driver, race: @race,
      window_start_at: slot_start, window_end_at: slot_end
    )

    if existing.nil?
      availability = DriverAvailability.create!(
        driver: driver, race: @race,
        window_start_at: slot_start, window_end_at: slot_end, status: :open
      )
    elsif existing.open?
      existing.update!(status: :tentative)
      availability = existing
    elsif existing.tentative?
      existing.update!(status: :blocked)
      availability = existing
    else
      existing.destroy!
      availability = nil
    end

    respond_to do |format|
      format.turbo_stream {
        render turbo_stream: turbo_stream.replace(
          "slot_#{driver.id}_#{slot_start.to_i}",
          partial: "driver_availabilities/slot",
          locals: { driver: driver, race: @race, slot_start: slot_start, availability: availability }
        )
      }
      format.html { redirect_to race_driver_availabilities_path(@race), status: :see_other }
    end
  end

  private

  def set_race
    @race = Race.find(params[:race_id])
  end

  def set_driver_availability
    @driver_availability = DriverAvailability.find(params[:id])
  end

  def driver_availability_params
    params.expect(driver_availability: [ :status, :driver_id, :window_start_at, :window_end_at ])
  end
end
