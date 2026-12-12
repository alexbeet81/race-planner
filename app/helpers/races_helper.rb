module RacesHelper
  WIZARD_STEP_LABELS = { "event" => "Event", "slot" => "Time slot", "car_class" => "Car Class", "drivers" => "Drivers",
                         "stints" => "Stints per turn", "review" => "Review", "share" => "Share" }.freeze
  WIZARD_QUESTIONS = { "event" => "Which race are you planning?", "slot" => "Which time slot?", "car_class" => "Which Car Class?",
                       "drivers" => "Who's driving?", "stints" => "How many Stints per turn?", "review" => "Review the Schedule" }.freeze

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

  def wizard_question(step, answers) = step == "slot" && answers[:preset] == "custom" ? "Race timing" : WIZARD_QUESTIONS[step]

  # The step pills. Past the Drivers step needs a named Driver, except on that step, where names may be typed but unsent.
  def wizard_steps(current, answers = {})
    steps = RacesController::WIZARD_STEPS + [ "share" ]
    at = steps.index(current)
    needs_named_driver = current != "drivers" && answers.fetch(:drivers, []).none? { it[:name].present? }
    steps.each_with_index.map do |step, index|
      { step:, label: "#{index + 1} · #{wizard_step_label(step, answers)}",
        state: { -1 => :done, 0 => :current, 1 => :future }[index <=> at],
        disabled: current == "share" || step == "share" || (needs_named_driver && index > steps.index("drivers")) }
    end
  end

  # Car Class figures as the board writes them: 88, 2.95.
  def figure(value) = number_with_precision(value, precision: 2, strip_insignificant_zeros: true)

  # The header countdown: to the Green Flag, then to the Chequered Flag while racing.
  def race_countdown(race, now = Time.current)
    started = race.started?(now)
    at = started ? race.chequered_flag_at : race.green_flag_at
    return t("races.countdown.finished") if now >= at

    left = (at - now).to_i
    days, hours, minutes = left / 86_400, left % 86_400 / 3600, left % 3600 / 60
    time = "#{"#{days}d " if days.positive?}#{format("%02d:%02d", hours, minutes)}"
    started ? t("races.countdown.chequered_flag", time:) : t("races.countdown.green_flag", time:)
  end
end
