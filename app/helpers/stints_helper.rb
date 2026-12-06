module StintsHelper
  # One moment on the race's two clocks: Real Time and Time of Day.
  def stint_clocks(schedule, at)
    real = tag.time(at.strftime("%H:%M"), datetime: at.iso8601, title: at.strftime("%-d %b %H:%M:%S UTC"))
    safe_join([ real, "Time of Day #{schedule.time_of_day(at).strftime("%H:%M")}" ], " · ")
  end

  # A Stint's start and Planned End in every Driver's Local Time, one line per time zone.
  def local_times(schedule, planned)
    lines = schedule.race.drivers.sort_by(&:name).group_by(&:time_zone).map do |zone, drivers|
      from, to = [ planned.start_at, planned.planned_end_at ].map { it.in_time_zone(zone) }
      tag.p("#{drivers.map(&:name).join(", ")} #{from.strftime("%H:%M")}–#{to.strftime("%H:%M %Z")}")
    end
    safe_join(lines)
  end
end
