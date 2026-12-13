module StintsHelper
  # A Stint's number on its Driver's colour, as the race day, grid and phone list draw it.
  def driver_chip(planned, css, unassigned: "bg-no-driver text-page")
    driver = planned.driver
    tag.span(planned.number, class: [ "inline-grid place-items-center shrink-0 font-mono font-semibold", css, (driver ? "text-page" : unassigned) ],
             style: ("background-color: #{driver.colour}" if driver))
  end

  # One moment on the race's two clocks: Real Time and Time of Day.
  def stint_clocks(race, at)
    real = tag.time(at.strftime("%H:%M"), class: "font-mono", datetime: at.iso8601, title: at.strftime("%-d %b %H:%M:%S UTC"))
    safe_join([ real, t("shared.time_of_day_html", time: mono(race.time_of_day(at).strftime("%H:%M"))) ], " · ")
  end

  # A Stint's start and end (Actual End, else Planned End) in every Driver's Local Time, one line per time zone.
  def local_times(drivers, planned)
    lines = drivers.sort_by(&:name).group_by(&:time_zone).map do |zone, in_zone|
      from, to = [ planned.start_at, planned.end_at ].map { it.in_time_zone(zone) }
      tag.p("#{in_zone.map(&:name).join(", ")} #{from.strftime("%H:%M")}–#{to.strftime("%H:%M %Z")}")
    end
    safe_join(lines)
  end

  # When a Driver must be in the car, in their Local Time (UTC with nobody on the Stint).
  def in_the_car_by(driver, at)
    at = at.in_time_zone(driver.time_zone) if driver
    safe_join([ tag.span(at.strftime("%H:%M"), class: "font-mono"), driver ? at.strftime("%Z") : "UTC" ], " ")
  end

  # A recorded stop's Actual End against its Planned End: "+25 min", "−3 min" or "on plan".
  def off_plan(planned)
    minutes = ((planned.actual_end_at - planned.planned_end_at) / 60).round
    minutes.zero? ? t("stints.on_plan") : t("stints.off_plan", minutes: format("%+d", minutes).sub("-", "−"))
  end
end
