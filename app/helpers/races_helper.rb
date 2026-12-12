module RacesHelper
  WIZARD_STEP_LABELS = { "event" => "Event", "slot" => "Time slot", "car_class" => "Car Class", "drivers" => "Drivers",
                         "stints" => "Stints per turn", "review" => "Review" }.freeze

  # Every wizard answer as hidden fields, so each step's form carries the others along. The step's own fields come
  # later in the form and win; Driver rows are left out on the Drivers step so a removed row stays removed.
  def wizard_hidden_fields(answers, drivers: true)
    fields = answers.except(:drivers).map { |key, value| hidden_field_tag("wizard[#{key}]", value, id: nil) }
    if drivers
      answers[:drivers].each_with_index do |driver, index|
        driver.each { |key, value| fields << hidden_field_tag("wizard[drivers][#{index}][#{key}]", value, id: nil) }
      end
    end
    safe_join(fields)
  end

  def wizard_step_label(step, answers) = step == "slot" && answers[:preset] == "custom" ? "Timing" : WIZARD_STEP_LABELS[step]

  # A UTC time, with the reader's own time filled in by the browser.
  def utc_and_local(time)
    safe_join([ time.utc.strftime("%a %-d %b %Y, %H:%M UTC"), " · ",
                tag.time(time.utc.strftime("%H:%M UTC"), datetime: time.iso8601, data: { controller: "local-time" }) ])
  end

  # The header countdown: to the Green Flag, then to the Chequered Flag while racing.
  def race_countdown(race, now = Time.current)
    flag, at = race.started?(now) ? [ "Chequered Flag", race.chequered_flag_at ] : [ "Green Flag", race.green_flag_at ]
    return "Finished" if now >= at

    left = (at - now).to_i
    days, hours, minutes = left / 86_400, left % 86_400 / 3600, left % 3600 / 60
    "#{flag} in #{"#{days}d " if days.positive?}#{format("%02d:%02d", hours, minutes)}"
  end
end
