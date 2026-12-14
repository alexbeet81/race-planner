class Driver < ApplicationRecord
  # Distinct on the dark UI; new Drivers take the first one their Race isn't using.
  PALETTE = %w[#f472b6 #38bdf8 #a3e635 #c084fc #fb923c #2dd4bf #facc15 #60a5fa #fb7185 #4ade80].freeze

  belongs_to :race
  has_secure_token :token

  has_many :stints, dependent: :nullify
  has_many :driver_availabilities, dependent: :destroy
  has_many :reference_laps, dependent: :destroy

  LapTime = Data.define(:seconds, :estimated, :starting_guess)

  before_validation :assign_colour, on: :create

  validates :name, presence: true
  validates :time_zone, inclusion: { in: ->(_) { time_zone_options.map(&:last) } }
  validates :colour, format: { with: /\A#\h{6}\z/ }
  validates :max_stints_in_a_row, numericality: { only_integer: true, greater_than_or_equal_to: 1 }, allow_nil: true

  # Named by token, never the database ID (ADR 0001): paths, forms and dom_id all go through these.
  def to_param = token
  def to_key = [ token ]

  # Time-zone choices: Rails' friendly list, keyed by IANA name.
  def self.time_zone_options
    ActiveSupport::TimeZone.all.uniq { it.tzinfo.name }.map { [ "(GMT#{it.formatted_offset}) #{it.tzinfo.name}", it.tzinfo.name ] }
  end

  def self.next_colour_for(race)
    used = race.drivers.pluck(:colour)
    PALETTE.find { !used.include?(it) } || PALETTE[used.size % PALETTE.size]
  end

  # The cell's Reference Lap, else the nearest in that Fuel Mode (wrapping midnight, ties go earlier) scaled
  # by the periods' factors, else for fuel-save the standard Lap Time × the fuel-save factor; or nil.
  def lap_time(period, fuel_mode)
    fuel_mode = fuel_mode.to_s
    laps = reference_laps.select { it.fuel_mode == fuel_mode }
    entered = laps.find { it.time_of_day_period_id == period.id }
    return LapTime.new(entered.lap_time, false, entered.starting_guess) if entered

    if laps.empty?
      standard = lap_time(period, :standard) if fuel_mode == "fuel_save"
      return standard && LapTime.new((standard.seconds * race.fuel_save_factor).round(3), true, false)
    end

    periods = race.time_of_day_periods.to_a
    target = periods.index { it.id == period.id }
    nearest = laps.min_by do |lap|
      before = (target - periods.index { it.id == lap.time_of_day_period_id }) % periods.size
      after = periods.size - before
      before <= after ? [ before, 0 ] : [ after, 1 ]
    end
    source = periods.find { it.id == nearest.time_of_day_period_id }
    LapTime.new((nearest.lap_time * period.factor / source.factor).round(3), true, false)
  end

  # Saves a whole Lap Time grid at once. cells: { period => { "standard" => "1:58.8", "fuel_save" => "" } };
  # a blank cell removes its Reference Lap, a missing one is left alone. Returns error messages; nothing is saved if there are any.
  def enter_reference_laps(cells)
    errors = []
    on_a_stint = Schedule.for(race).stints.any? { it.driver == self } # before the change, which can empty the Schedule
    transaction do
      reference_laps.standard.where(starting_guess: true).destroy_all if cells.values.any? { it["standard"].present? }
      cells.each do |period, typed|
        FuelMode::MODES.each do |mode|
          next unless typed.key?(mode)
          lap = reference_laps.find_or_initialize_by(time_of_day_period: period, fuel_mode: mode)
          if typed[mode].blank?
            lap.destroy! if lap.persisted?
          else
            lap.lap_time = typed[mode].to_s
            errors += lap.errors.full_messages.map { I18n.t("drivers.reference_laps.cell_error", period: period.name, fuel_mode: FuelMode.label(mode), error: it) } unless lap.save
          end
        end
      end
      errors << I18n.t("drivers.reference_laps.needs_standard", name:) if on_a_stint && !standard_reference_lap?
      raise ActiveRecord::Rollback if errors.any?
    end
    reference_laps.reset
    errors
  end

  # Only for a Driver added on the Drivers page: wizard and copied Drivers bring their own laps.
  def give_starting_guesses
    others = race.drivers.includes(:reference_laps).where.not(id:)
    race.time_of_day_periods.each do |period|
      times = others.filter_map { it.lap_time(period, :standard)&.seconds }.sort
      next if times.empty?
      median = (times[(times.size - 1) / 2] + times[times.size / 2]) / 2
      reference_laps.create!(time_of_day_period: period, fuel_mode: "standard", lap_time: median.round(3), starting_guess: true)
    end
  end

  # Needed before driving a Stint.
  def standard_reference_lap? = reference_laps.standard.exists?

  private

  def assign_colour
    self.colour = self.class.next_colour_for(race) if colour.blank? && race
  end
end
