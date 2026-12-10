class StintsController < ApplicationController
  before_action :set_race

  def index
    @schedule = Schedule.for(@race)
  end

  # Stints are addressed by number: one the team hasn't touched yet gets its row on first save.
  def update
    stint = @race.stints.find_or_initialize_by(number: params[:id])
    before = stint_params.keys.index_with { stint.public_send(it) }
    if stint.update(stint_params)
      if (undo = undo_for(stint, before))
        redirect_to race_stints_path(@race), flash: { undo: }, status: :see_other
      else
        redirect_to race_stints_path(@race), notice: "Stint #{stint.number} saved.", status: :see_other
      end
    else
      redirect_to race_stints_path(@race), alert: stint.errors.full_messages.to_sentence, status: :see_other
    end
  end

  private

  # The Undo toast: what changed, and the previous values to send back as an ordinary update.
  # Only this browser sees it (flash); teammates just get the live refresh.
  def undo_for(stint, before)
    columns = UNDO_LABELS.keys & stint.saved_changes.keys
    return if columns.empty?

    values = before.select { |param, _| columns.include?(column_for(param)) }.transform_values(&:to_s)
    changes = columns.map { "#{UNDO_LABELS[it]} → #{undo_value(stint, it)}" }
    { "stint" => stint.number, "description" => "Stint #{stint.number}: #{changes.join(", ")}", "values" => values }
  end

  UNDO_LABELS = { "driver_id" => "Driver", "fuel_mode" => "Fuel Mode", "change_tyres" => "Change tyres",
                  "pace_adjustment" => "Pace Adjustment", "actual_end_at" => "Actual End",
                  "actual_laps" => "Actual Laps", "actual_in_lap" => "Actual In-Lap" }.freeze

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

  def set_race
    @race = Race.find_by!(token: params[:race_id])
    remember_race(@race)
  end

  def stint_params
    params.expect(stint: [ :driver_id, :fuel_mode, :change_tyres, :pace_adjustment,
                           :actual_end_date, :actual_end_time, :actual_laps, :actual_in_lap ])
  end
end
