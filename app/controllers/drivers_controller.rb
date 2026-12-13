class DriversController < ApplicationController
  before_action :set_race
  before_action :set_driver, only: %i[show update destroy]

  def index
    @drivers = @race.drivers.order(:name)
  end

  def show
  end

  def create
    save_and_return @race.drivers.build(driver_params), t("flash.driver_added")
  end

  def update
    if @driver.update(driver_params)
      redirect_to race_drivers_path(@race), status: :see_other
    else
      # Autosave shows this next to the field, keeping what was typed (plain text: Turbo renders nothing over the page).
      render plain: @driver.errors.full_messages.to_sentence, status: :unprocessable_entity
    end
  end

  def destroy
    @driver.destroy!
    redirect_to race_drivers_path(@race), notice: t("flash.driver_removed", name: @driver.name), status: :see_other
  end

  private

  def save_and_return(driver, notice)
    if driver.save
      redirect_to race_drivers_path(@race), notice:, status: :see_other
    else
      redirect_to race_drivers_path(@race), alert: driver.errors.full_messages.to_sentence, status: :see_other
    end
  end

  def set_race
    @race = Race.find_by!(token: params[:race_id])
    remember_race(@race)
  end

  def set_driver
    @driver = @race.drivers.find_by!(token: params[:id])
  end

  def driver_params
    params.expect(driver: [ :name, :time_zone, :colour, :max_stints_in_a_row ])
  end
end
