module ApplicationHelper
  def format_interval(interval)
    return "—" unless interval
    total = interval.to_i
    h = total / 3600
    m = (total % 3600) / 60
    s = total % 60
    s > 0 ? format("%d:%02d:%02d", h, m, s) : format("%d:%02d", h, m)
  end
end
