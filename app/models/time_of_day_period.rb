class TimeOfDayPeriod < ApplicationRecord
  include TypedTimeParts
  include FactorAsPercent

  belongs_to :race
  has_many :reference_laps, dependent: :destroy

  typed_time_of_day :start_time_of_day
  factor_as_percent :factor, as: :percent_slower

  validates :name, :start_time_of_day, presence: true
  validates :start_time_of_day, uniqueness: { scope: :race_id, message: "already starts another period" }
  validates :factor, numericality: { greater_than: 0 }
end
