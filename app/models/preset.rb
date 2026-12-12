# A well-known sim event a new Race can start from (GLOSSARY: Preset). Read from config/presets.yml; a Race
# copies the timing, periods and figures it needs, so nothing in the database points back here.
Preset = Data.define(:key, :name, :track, :hours, :placeholder, :periods, :slots, :car_classes) do
  const_set :Slot, Data.define(:session_start, :green_flag_at, :time_of_day)
  const_set :CarClass, Data.define(:name, :fuel_tank, :fuel_per_lap, :pit_stop_seconds, :typical_lap) {
    def self.from(figures) = new(**figures, fuel_tank: figures[:fuel_tank].to_d, fuel_per_lap: figures[:fuel_per_lap].to_d)
  }

  # Upcoming first, by their next Green Flag; Presets with every slot gone come last.
  def self.all(at = Time.current)
    data[:presets].sort_by { [ it.next_slot(at) ? 0 : 1, it.next_slot(at)&.green_flag_at || it.slots.first.green_flag_at ] }
  end

  def self.find(key) = data[:presets].find { it.key == key.to_s }

  # The Car Classes for a custom race, with track-less figures.
  def self.car_classes = data[:car_classes]

  def self.data
    @data ||= YAML.load_file(Rails.root.join("config/presets.yml"), aliases: true).deep_symbolize_keys.then do |yaml|
      utc = ActiveSupport::TimeZone["UTC"]
      {
        car_classes: yaml[:car_classes].map { self::CarClass.from(it) },
        presets: yaml[:presets].map do |preset|
          new(**preset.except(:slots, :car_classes, :placeholder), placeholder: preset.fetch(:placeholder, false),
              slots: preset[:slots].map { |slot| self::Slot.new(**slot, session_start: utc.parse(slot[:session_start]), green_flag_at: utc.parse(slot[:green_flag_at])) },
              car_classes: preset[:car_classes].map { self::CarClass.from(it) })
        end
      }
    end
  end

  def next_slot(at = Time.current) = slots.select { it.green_flag_at >= at }.min_by(&:green_flag_at)

  def car_class(name) = car_classes.find { it.name == name.to_s }
end
