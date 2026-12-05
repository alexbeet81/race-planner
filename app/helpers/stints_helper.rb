module StintsHelper
  # One moment on the three clocks: Real Time, Time of Day and, for a Stint with a Driver, their Local Time.
  def stint_clocks(plan, at, driver)
    real = tag.time(at.strftime("%H:%M"), datetime: at.iso8601, title: at.strftime("%-d %b %H:%M:%S UTC"))
    clocks = [ real, "ToD #{plan.time_of_day(at).strftime("%H:%M")}" ]
    clocks << "#{driver.name} #{at.in_time_zone(driver.time_zone).strftime("%H:%M %Z")}" if driver
    safe_join(clocks, " · ")
  end
end
