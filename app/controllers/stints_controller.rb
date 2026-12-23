class StintsController < ApplicationController
  include AvailabilityParts

  before_action :set_race
  # The edit lock (ADR 0003) covers Availability Lanes only: Stint updates from there send `lanes`; the Schedule doesn't.
  before_action :refuse_during_others_edit, only: %i[update unassign_all], if: :from_lanes?

  # Stint columns the Undo toast describes, in display order.
  UNDO_COLUMNS = %w[driver_id fuel_mode change_tyres pace_adjustment actual_end_at actual_laps actual_in_lap].freeze

  def index
    @schedule = Schedule.for(@race)
  end

  # One Stint's panel in Edit Stints, loaded into the lanes when it's clicked.
  def show
    request.session_options[:skip] = true # sends no session cookie: a late answer would bring back a used Undo
    @lanes = AvailabilityLanes.new(@race, chosen_driver:, params:, stint: params[:id])
  end

  # Stints are addressed by number: one the team hasn't touched yet gets its row on first save.
  def update
    stint = @race.stints.find_or_initialize_by(number: params[:id])
    attributes = stint_attributes(stint_params)
    before = attributes.keys.index_with { it == "driver" ? stint.driver&.token : stint.public_send(it) }
    if stint.update(attributes)
      EditLock.release(@race, presence_id)
      PresenceChannel.changed(@race, row: "stint_#{stint.number}", by: chosen_driver, from: presence_id)
      undo = undo_for(stint, before)
      return render_changed_parts(undo:) if availability_page
      redirect_back_or_to race_stints_path(@race), flash: { undo: }.compact, status: :see_other
    else
      # Autosave shows this next to the field, keeping what was typed (plain text: Turbo renders nothing over the page).
      render plain: stint.errors.full_messages.to_sentence, status: :unprocessable_entity
    end
  end

  # "Unassign all Stints" (Availability tab): one operation on the Race, clearing only each Stint's Driver.
  def unassign_all
    assigned = @race.stints.assigned
    drivers = assigned.joins(:driver).pluck(:number, "drivers.token").to_h { |number, token| [ number.to_s, token ] }
    assigned.update_all(driver_id: nil)
    EditLock.release(@race, presence_id)
    @race.refresh_open_pages
    undo = { "description" => t("flash.undo.stints_unassigned", count: drivers.size), "drivers" => drivers }
    return render_changed_parts(undo:) if availability_page
    redirect_back_or_to race_driver_availabilities_path(@race), flash: { undo: }, status: :see_other # keeps the lanes' mode
  end

  # Its Undo: puts back the previous Drivers ({ Stint number => Driver token }), skipping any no longer in the Race.
  def reassign
    drivers = @race.drivers.index_by(&:token)
    params.expect(drivers: {}).to_h.each do |number, token|
      next unless (driver = drivers[token])
      @race.stints.where(number:).update_all(driver_id: driver.id)
    end
    @race.refresh_open_pages
    notice = t("flash.drivers_put_back")
    if availability_page
      flash.now[:notice] = notice
      return render_changed_parts(undo: nil)
    end
    redirect_back_or_to race_driver_availabilities_path(@race), notice:, status: :see_other
  end

  private

  def from_lanes? = action_name == "unassign_all" || params[:lanes].present? # unassign_all is only on the lanes

  # The Undo toast: what changed, and the previous values to send back as an ordinary update.
  # Only this browser sees it (flash); teammates just get the live refresh.
  def undo_for(stint, before)
    columns = UNDO_COLUMNS & stint.saved_changes.keys
    return if columns.empty?

    values = before.select { |param, _| columns.include?(column_for(param)) }.transform_values(&:to_s)
    description = if before.key?("actual_end_at") && stint.actual_end_at # race day's "Car rejoined"
      t("flash.undo.stint_recorded", number: stint.number, time: stint.actual_end_at.strftime("%H:%M:%S"))
    else
      changes = columns.map { t("flash.undo.change", column: undo_label(it), value: undo_value(stint, it)) }.join(", ")
      t("flash.undo.stint_changed", number: stint.number, changes:)
    end
    { "stint" => stint.number, "description" => description, "values" => values }
  end

  # actual_end_date / actual_end_time are typed parts of actual_end_at; `driver` is the Driver's token.
  def column_for(param) = param == "driver" ? "driver_id" : param.to_s.sub(/\Aactual_end_(date|time)\z/, "actual_end_at")

  def undo_label(column)
    { "driver_id" => t("flash.undo.columns.driver_id"), "fuel_mode" => t("flash.undo.columns.fuel_mode"),
      "change_tyres" => t("flash.undo.columns.change_tyres"), "pace_adjustment" => t("flash.undo.columns.pace_adjustment"),
      "actual_end_at" => t("flash.undo.columns.actual_end_at"), "actual_laps" => t("flash.undo.columns.actual_laps"),
      "actual_in_lap" => t("flash.undo.columns.actual_in_lap") }[column]
  end

  def undo_value(stint, column)
    case column
    when "driver_id" then stint.driver&.name || t("shared.unassigned")
    when "fuel_mode" then FuelMode.label(stint.fuel_mode)
    when "change_tyres" then stint.change_tyres ? t("flash.undo.yes") : t("flash.undo.no")
    when "actual_end_at" then stint.actual_end_at&.strftime("%H:%M") || t("flash.undo.none")
    else stint[column].presence || t("flash.undo.none")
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

  # `driver` is a token, found through the Race (another Race's is 404); blank means unassigned.
  def stint_params
    params.expect(stint: [ :driver, :fuel_mode, :change_tyres, :pace_adjustment,
                           :actual_end_at, :actual_end_date, :actual_end_time, :actual_laps, :actual_in_lap ])
  end

  def stint_attributes(attributes)
    return attributes unless attributes.key?(:driver)
    token = attributes[:driver].presence
    attributes.merge(driver: token && @race.drivers.find_by!(token:))
  end
end
