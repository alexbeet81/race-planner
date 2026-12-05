class DriversController < ApplicationController
  before_action :set_race
  before_action :set_driver, only: %i[show edit update destroy]

  def index
    @drivers = @race.drivers.order(:name)
  end

  def show
  end

  def new
    @driver = @race.drivers.build
  end

  def edit
  end

  def create
    @driver = @race.drivers.build(driver_params)

    respond_to do |format|
      if @driver.save
        format.html { redirect_to race_drivers_path(@race), notice: "Driver was successfully created." }
        format.json { render :show, status: :created, location: [ @race, @driver ] }
      else
        format.html { render :new, status: :unprocessable_entity }
        format.json { render json: @driver.errors, status: :unprocessable_entity }
      end
    end
  end

  def update
    respond_to do |format|
      if @driver.update(driver_params)
        format.html { redirect_to race_drivers_path(@race), notice: "Driver was successfully updated.", status: :see_other }
        format.json { render :show, status: :ok, location: [ @race, @driver ] }
      else
        format.html { render :edit, status: :unprocessable_entity }
        format.json { render json: @driver.errors, status: :unprocessable_entity }
      end
    end
  end

  def destroy
    @driver.destroy!

    respond_to do |format|
      format.html { redirect_to race_drivers_path(@race), notice: "Driver was successfully removed.", status: :see_other }
      format.json { head :no_content }
    end
  end

  private

  def set_race
    @race = Race.find_by!(token: params[:race_id])
    remember_race(@race)
  end

  def set_driver
    @driver = @race.drivers.find(params[:id])
  end

  def driver_params
    params.expect(driver: [ :name ])
  end
end
