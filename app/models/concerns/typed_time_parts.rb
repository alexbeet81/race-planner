# Lets a form edit a duration as separate number boxes (hours + minutes, minutes + seconds)
# and a real time as a date picker plus a typed 24-hour "HH:MM", instead of the browser's slow pickers.
module TypedTimeParts
  extend ActiveSupport::Concern

  included do
    validate { @mistyped_times&.each { |attribute| errors.add(attribute, "time must be typed as HH:MM, e.g. 08:00") } }
  end

  UNIT_SECONDS = { hours: 3600, minutes: 60, seconds: 1 }.freeze
  HH_MM = /\A([01]?\d|2[0-3]):[0-5]\d\z/
  HH_MM_SS = /\A([01]?\d|2[0-3]):[0-5]\d(:[0-5]\d)?\z/

  class_methods do
    # duration_parts :race_duration, :hours, :minutes → race_duration_hours / race_duration_minutes
    def duration_parts(attribute, *units)
      units.each do |unit|
        define_method(:"#{attribute}_#{unit}") do
          typed_parts(attribute) { split_duration(self[attribute], units) }[unit]
        end

        define_method(:"#{attribute}_#{unit}=") do |value|
          parts = typed_parts(attribute) { split_duration(self[attribute], units) }
          parts[unit] = value
          seconds = units.sum { |u| parts[u].to_s.strip.to_d * UNIT_SECONDS[u] }
          self[attribute] = parts.values.all?(&:blank?) ? nil : ActiveSupport::Duration.build(seconds)
        end
      end
    end

    # datetime_parts :green_flag_at, as: :green_flag → green_flag_date ("2026-09-19") / green_flag_time ("08:00")
    def datetime_parts(attribute, as: attribute)
      %i[date time].each do |part|
        define_method(:"#{as}_#{part}") { typed_parts(attribute) { split_datetime(self[attribute]) }[part] }

        define_method(:"#{as}_#{part}=") do |value|
          parts = typed_parts(attribute) { split_datetime(self[attribute]) }
          parts[part] = value.to_s.strip
          time_ok = parts[:time].blank? || parts[:time].match?(HH_MM)
          (@mistyped_times ||= Set.new).public_send(time_ok ? :delete : :add, attribute)
          self[attribute] = (Time.zone.parse("#{parts[:date]} #{parts[:time]}") if parts[:date].present? && parts[:time].present? && time_ok)
        end
      end
    end

    # A time-of-day column typed as "HH:MM": refuse anything else rather than let Rails guess ("8pm").
    def typed_time_of_day(*attributes)
      attributes.each do |attribute|
        validate do
          raw = read_attribute_before_type_cast(attribute)
          # Seconds allowed only because Postgres hands stored times back as "08:00:00".
          next if !raw.is_a?(String) || raw.blank? || raw.strip.match?(HH_MM_SS)
          errors.add(attribute, "must be typed as HH:MM, e.g. 08:00")
        end
      end
    end
  end

  def reload(*)
    @typed_parts = @mistyped_times = nil
    super
  end

  private

  def typed_parts(attribute)
    (@typed_parts ||= {})[attribute] ||= yield
  end

  def split_datetime(time) = { date: time&.strftime("%Y-%m-%d"), time: time&.strftime("%H:%M") }

  # 86400 s in [:hours, :minutes] → { hours: 24, minutes: 0 }; the last unit keeps any fraction.
  def split_duration(duration, units)
    return units.index_with { nil } unless duration

    remaining = duration.to_f
    units.each_with_index.to_h do |unit, i|
      size = UNIT_SECONDS[unit]
      amount = i == units.size - 1 ? (remaining / size).round(3) : (remaining / size).floor
      remaining -= amount * size
      [ unit, amount == amount.to_i ? amount.to_i : amount ]
    end
  end
end
