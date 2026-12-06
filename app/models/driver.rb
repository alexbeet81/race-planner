class Driver < ApplicationRecord
  # Distinct on the dark UI; new Drivers take the first one their Race isn't using.
  PALETTE = %w[#f59e0b #38bdf8 #f472b6 #4ade80 #a78bfa #fb7185 #2dd4bf #facc15 #60a5fa #fb923c].freeze

  belongs_to :race

  has_many :stints, dependent: :nullify
  has_many :driver_availabilities, dependent: :destroy
  has_many :reference_laps, dependent: :destroy

  LapTime = Data.define(:seconds, :estimated)

  before_validation :assign_colour, on: :create

  validates :name, presence: true
  validates :time_zone, inclusion: { in: ->(_) { time_zone_options.map(&:last) }, message: "isn't a known time zone" }
  validates :colour, format: { with: /\A#\h{6}\z/, message: "must be a colour like #f59e0b" }
  validates :max_stints_in_a_row, numericality: { only_integer: true, greater_than_or_equal_to: 1 }, allow_nil: true

  # Time-zone choices: Rails' friendly list, keyed by IANA name.
  def self.time_zone_options
    ActiveSupport::TimeZone.all.uniq { it.tzinfo.name }.map { [ "(GMT#{it.formatted_offset}) #{it.tzinfo.name}", it.tzinfo.name ] }
  end

  def self.next_colour_for(race)
    used = race.drivers.pluck(:colour)
    PALETTE.find { !used.include?(it) } || PALETTE[used.size % PALETTE.size]
  end

  # The Lap Time for one Time-of-Day Period and Fuel Mode, or nil when there's nothing to estimate from:
  # 1. the Reference Lap for that cell;
  # 2. else the nearest Reference Lap in the same Fuel Mode (periods wrap round midnight; on a tie the one
  #    before), scaled by the two periods' factors;
  # 3. else, for fuel-save, the standard Lap Time × the Race's fuel-save factor.
  def lap_time(period, fuel_mode)
    fuel_mode = fuel_mode.to_s
    laps = reference_laps.select { it.fuel_mode == fuel_mode }
    entered = laps.find { it.time_of_day_period_id == period.id }
    return LapTime.new(entered.lap_time, false) if entered

    if laps.empty?
      standard = lap_time(period, :standard) if fuel_mode == "fuel_save"
      return standard && LapTime.new((standard.seconds * race.fuel_save_factor).round(3), true)
    end

    periods = race.time_of_day_periods.to_a
    target = periods.index { it.id == period.id }
    nearest = laps.min_by do |lap|
      before = (target - periods.index { it.id == lap.time_of_day_period_id }) % periods.size
      after = periods.size - before
      before <= after ? [ before, 0 ] : [ after, 1 ]
    end
    source = periods.find { it.id == nearest.time_of_day_period_id }
    LapTime.new((nearest.lap_time * period.factor / source.factor).round(3), true)
  end

  # Saves a whole Lap Time grid at once. cells: { period => { "standard" => "1:58.8", "fuel_save" => "" } };
  # a blank cell removes its Reference Lap, a missing one is left alone. Returns error messages; nothing is saved if there are any.
  def enter_reference_laps(cells)
    errors = []
    on_a_stint = Schedule.for(race).stints.any? { it.driver == self } # before the change, which can empty the Schedule
    transaction do
      cells.each do |period, typed|
        ReferenceLap.fuel_modes.each_key do |mode|
          next unless typed.key?(mode)
          lap = reference_laps.find_or_initialize_by(time_of_day_period: period, fuel_mode: mode)
          if typed[mode].blank?
            lap.destroy! if lap.persisted?
          else
            lap.lap_time = typed[mode].to_s
            errors += lap.errors.full_messages.map { "#{period.name} #{ReferenceLap.fuel_mode_label(mode)}: #{it}" } unless lap.save
          end
        end
      end
      errors << "#{name} is on a Stint, so needs at least one standard Reference Lap" if on_a_stint && !standard_reference_lap?
      raise ActiveRecord::Rollback if errors.any?
    end
    reference_laps.reset
    errors
  end

  # Needed before driving a Stint.
  def standard_reference_lap? = reference_laps.standard.exists?

  private

  def assign_colour
    self.colour = self.class.next_colour_for(race) if colour.blank? && race
  end
end
