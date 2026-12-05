class ReferenceLap < ApplicationRecord
  # m:ss.sss, e.g. 1:58.8. A bare number is refused: 118.8 or 1.588 could mean anything.
  TYPED = /\A(\d{1,2}):([0-5]\d(?:\.\d{1,3})?)\z/

  belongs_to :driver
  belongs_to :time_of_day_period

  delegate :race, to: :driver

  enum :fuel_mode, { standard: "standard", fuel_save: "fuel_save" }, validate: true

  validates :lap_time, numericality: { greater_than: 0 }, unless: -> { @mistyped }
  validates :fuel_mode, uniqueness: { scope: %i[driver_id time_of_day_period_id] }
  validate { errors.add(:lap_time, "must be typed as m:ss.sss, e.g. 1:58.8") if @mistyped }

  def self.fuel_mode_label(mode) = mode.to_s.dasherize

  def lap_time=(value)
    return super unless value.is_a?(String)
    match = TYPED.match(value.strip)
    @mistyped = match.nil?
    super(match && match[1].to_i * 60 + match[2].to_d)
  end
end
