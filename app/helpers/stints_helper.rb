module StintsHelper
  # One moment on the race's two clocks: Real Time and Time of Day.
  def stint_clocks(race, at)
    real = tag.time(at.strftime("%H:%M"), datetime: at.iso8601, title: at.strftime("%-d %b %H:%M:%S UTC"))
    safe_join([ real, "Time of Day #{race.time_of_day(at).strftime("%H:%M")}" ], " · ")
  end

  # A Stint's start and end (Actual End, else Planned End) in every Driver's Local Time, one line per time zone.
  def local_times(drivers, planned)
    lines = drivers.sort_by(&:name).group_by(&:time_zone).map do |zone, in_zone|
      from, to = [ planned.start_at, planned.end_at ].map { it.in_time_zone(zone) }
      tag.p("#{in_zone.map(&:name).join(", ")} #{from.strftime("%H:%M")}–#{to.strftime("%H:%M %Z")}")
    end
    safe_join(lines)
  end
end
