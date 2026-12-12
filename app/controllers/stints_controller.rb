class StintsController < ApplicationController
  before_action :set_race
  # The edit lock (ADR 0003) covers Availability Lanes only: Stint updates from there send `lanes`; the Schedule doesn't.
  before_action :refuse_during_others_edit, only: %i[update unassign_all], if: :from_lanes?

  # Stint columns the Undo toast describes, in display order.
  UNDO_LABELS = {
    "driver_id" => "Driver",
    "fuel_mode" => "Fuel Mode",
    "change_tyres" => "Change tyres",
    "pace_adjustment" => "Pace Adjustment",
    "actual_end_at" => "Actual End",
    "actual_laps" => "Actual Laps",
    "actual_in_lap" => "Actual In-Lap"
  }.freeze

  def index
    @schedule = Schedule.for(@race)
  end

  # Stints are addressed by number: one the team hasn't touched yet gets its row on first save.
  def update
    stint = @race.stints.find_or_initialize_by(number: params[:id])
    before = stint_params.keys.index_with { stint.public_send(it) }
    if stint.update(stint_params)
      EditLock.release(@race, presence_id)
      PresenceChannel.changed(@race, row: "stint_#{stint.number}", by: chosen_driver, from: presence_id)
      undo = undo_for(stint, before)
      respond_to do |format|
        format.html { redirect_back_or_to race_stints_path(@race), flash: { undo: }.compact, status: :see_other }
        format.json { flash[:undo] = undo if undo; head :no_content } # a Stint drop on the lanes; its morph shows the Undo
      end
    else
      # Autosave shows this next to the field, keeping what was typed (plain text: Turbo renders nothing over the page).
      render plain: stint.errors.full_messages.to_sentence, status: :unprocessable_entity
    end
  end

  # "Unassign all Stints" (Availability tab): one operation on the Race, clearing only each Stint's Driver.
  def unassign_all
    assigned = @race.stints.assigned
    drivers = assigned.pluck(:number, :driver_id).to_h { |number, driver_id| [ number.to_s, driver_id.to_s ] }
    assigned.update_all(driver_id: nil)
    EditLock.release(@race, presence_id)
    @race.refresh_open_pages
    undo = { "description" => "#{helpers.pluralize(drivers.size, "Stint")} unassigned.", "drivers" => drivers }
    redirect_to race_driver_availabilities_path(@race), flash: { undo: }, status: :see_other
  end

  # Its Undo: puts back the previous Drivers ({ Stint number => Driver id }), skipping any no longer in the Race.
  def reassign
    driver_ids = @race.drivers.ids
    params.expect(drivers: {}).to_h.each do |number, driver_id|
      next unless driver_ids.include?(driver_id.to_i)
      @race.stints.where(number:).update_all(driver_id:)
    end
    @race.refresh_open_pages
    redirect_to race_driver_availabilities_path(@race), notice: t("flash.drivers_put_back"), status: :see_other
  end

  private

  def from_lanes? = action_name == "unassign_all" || params[:lanes].present? # unassign_all is only on the lanes

  # The Undo toast: what changed, and the previous values to send back as an ordinary update.
  # Only this browser sees it (flash); teammates just get the live refresh.
  def undo_for(stint, before)
    columns = UNDO_LABELS.keys & stint.saved_changes.keys
    return if columns.empty?

    values = before.select { |param, _| columns.include?(column_for(param)) }.transform_values(&:to_s)
    description = if before.key?("actual_end_at") && stint.actual_end_at # race day's "Car rejoined"
      "Stint #{stint.number} recorded at #{stint.actual_end_at.strftime("%H:%M:%S")}. Later Stints moved for everyone."
    else
      "Stint #{stint.number}: #{columns.map { "#{UNDO_LABELS[it]} → #{undo_value(stint, it)}" }.join(", ")}"
    end
    { "stint" => stint.number, "description" => description, "values" => values }
  end

  # actual_end_date / actual_end_time are typed parts of actual_end_at.
  def column_for(param) = param.to_s.sub(/\Aactual_end_(date|time)\z/, "actual_end_at")

  def undo_value(stint, column)
    case column
    when "driver_id" then stint.driver&.name || "Unassigned"
    when "fuel_mode" then FuelMode.label(stint.fuel_mode)
    when "change_tyres" then stint.change_tyres ? "yes" : "no"
    when "actual_end_at" then stint.actual_end_at&.strftime("%H:%M") || "none"
    else stint[column].presence || "none"
    end
  end

  # Plain text, so autosave shows it next to the field and Turbo renders nothing over the page.
  def refuse_during_others_edit
    render plain: t("edit_lock.refusal"), status: :conflict if EditLock.held_by_other?(@race, presence_id)
  end

  def set_race
    @race = Race.find_by!(token: params[:race_id])
    remember_race(@race)
  end

  def stint_params
    params.expect(stint: [ :driver_id, :fuel_mode, :change_tyres, :pace_adjustment,
                           :actual_end_at, :actual_end_date, :actual_end_time, :actual_laps, :actual_in_lap ])
  end
end
