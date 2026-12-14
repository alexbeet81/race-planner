module ApplicationHelper
  # An icon from app/assets/images/icons, inlined so it takes the text colour (currentColor).
  def icon(name, css)
    svg = Rails.root.join("app/assets/images/icons/#{name}.svg").read
    svg.sub("<svg ", %(<svg aria-hidden="true" class="#{ERB::Util.h(css)}" )).html_safe
  end

  # A number inside a sentence, set in mono like the numbers around it; for *_html locale keys.
  def mono(value)
    tag.span(value, class: "font-mono")
  end

  def format_interval(interval)
    return "—" unless interval
    total = interval.to_i
    h = total / 3600
    m = (total % 3600) / 60
    s = total % 60
    s > 0 ? format("%d:%02d:%02d", h, m, s) : format("%d:%02d", h, m)
  end

  # Seconds as m:ss.sss, keeping at least one decimal: 118.8 → "1:58.8", 120 → "2:00.0".
  def format_lap_time(seconds)
    minutes, rest = seconds.to_d.round(3).divmod(60)
    format("%d:%06.3f", minutes, rest).sub(/0{1,2}\z/, "")
  end

  # An autosaving form's data attributes, with autosave_controller's wording from en.yml.
  def autosave_data
    { controller: "autosave", action: "change->autosave#save keydown->autosave#keydown",
      autosave_texts_value: { saving: t("shared.autosave.saving"), saved: t("shared.autosave.saved"),
                              notSaved: t("shared.autosave.not_saved"), unreachable: t("shared.autosave.unreachable") } }
  end

  # A typed 24-hour "HH:MM" box: browsers' time pickers are slow and may show AM/PM.
  def hh_mm_field(form, attribute, value:, **options)
    form.text_field attribute, value: value.respond_to?(:strftime) ? value.strftime("%H:%M") : value,
      placeholder: "08:00", inputmode: "numeric", maxlength: 5, autocomplete: "off",
      pattern: "([01]?[0-9]|2[0-3]):[0-5][0-9]", title: "24-hour time, e.g. 08:00", **options
  end
end
