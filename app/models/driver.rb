class Driver < ApplicationRecord
  # Distinct on the dark UI; new Drivers take the first one their Race isn't using.
  PALETTE = %w[#f59e0b #38bdf8 #f472b6 #4ade80 #a78bfa #fb7185 #2dd4bf #facc15 #60a5fa #fb923c].freeze

  belongs_to :race

  has_many :stints, dependent: :nullify
  has_many :driver_availabilities, dependent: :destroy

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

  private

  def assign_colour
    self.colour = self.class.next_colour_for(race) if colour.blank? && race
  end
end
