module RacesHelper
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

  def wizard_step_label(step, answers)
    return t("races.wizard.steps.timing") if step == "slot" && answers[:preset] == "custom"

    { "event" => t("races.wizard.steps.event"), "slot" => t("races.wizard.steps.slot"), "car_class" => t("races.wizard.steps.car_class"),
      "drivers" => t("races.wizard.steps.drivers"), "stints" => t("races.wizard.steps.stints"), "review" => t("races.wizard.steps.review"),
      "share" => t("races.wizard.steps.share") }[step]
  end

  def wizard_question(step, answers)
    return t("races.wizard.questions.timing") if step == "slot" && answers[:preset] == "custom"

    { "event" => t("races.wizard.questions.event"), "slot" => t("races.wizard.questions.slot"),
      "car_class" => t("races.wizard.questions.car_class"), "drivers" => t("races.wizard.questions.drivers"),
      "stints" => t("races.wizard.questions.stints"), "review" => t("races.wizard.questions.review") }[step]
  end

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
