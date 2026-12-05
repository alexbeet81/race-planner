module ApplicationHelper
  def format_interval(interval)
    return "—" unless interval
    total = interval.to_i
    h = total / 3600
    m = (total % 3600) / 60
    s = total % 60
    s > 0 ? format("%d:%02d:%02d", h, m, s) : format("%d:%02d", h, m)
  end

  # A typed 24-hour "HH:MM" box: browsers' time pickers are slow and may show AM/PM.
  def hh_mm_field(form, attribute, value:, **options)
    form.text_field attribute, value: value.respond_to?(:strftime) ? value.strftime("%H:%M") : value,
      placeholder: "08:00", inputmode: "numeric", maxlength: 5, autocomplete: "off",
      pattern: "([01]?[0-9]|2[0-3]):[0-5][0-9]", title: "24-hour time, e.g. 08:00", **options
  end
end
