class TimeOfDayPeriod < ApplicationRecord
  include TypedTimeParts
  include FactorAsPercent

  belongs_to :race
  has_secure_token :token
  # Runs before the Reference Laps go, so it can still see them.
  before_destroy :keep_a_standard_reference_lap_for_drivers_on_stints, unless: :destroyed_by_association
  has_many :reference_laps, dependent: :destroy

  typed_time_of_day :start_time_of_day
  factor_as_percent :factor, as: :percent_slower

  validates :name, :start_time_of_day, presence: true
  validates :start_time_of_day, uniqueness: { scope: :race_id, message: "already starts another period" }
  validates :factor, numericality: { greater_than: 0 }

  # Named by token, never the database ID (ADR 0001): paths, forms and dom_id all go through these.
  def to_param = token
  def to_key = [ token ]

  private

  # As the Lap Time grid: a Driver on a Stint can't lose their last standard Reference Lap.
  def keep_a_standard_reference_lap_for_drivers_on_stints
    stranded = Schedule.for(race).stints.filter_map(&:driver).uniq.reject do |driver|
      driver.reference_laps.standard.where.not(time_of_day_period_id: id).exists?
    end
    return if stranded.empty?

    errors.add(:base, "#{stranded.map(&:name).to_sentence} #{stranded.one? ? "is" : "are"} on a Stint and would have no standard Reference Lap left")
    throw :abort
  end
end
