# Parts of a page the browser can update one at a time: each carries a version (data-part), so an answer
# (driver_availabilities/parts) sends only those whose version isn't the one the browser has.
module PagePartsHelper
  Part = Data.define(:html, :version, :inner)

  # A part that holds other parts needs a `version:` listing what the rest of it shows, or it would be resent with each.
  def page_part(id, element = :div, version: nil, data: {}, **attributes, &)
    @page_parts ||= {}
    before = @page_parts.keys
    content = capture(&).to_s.gsub(/^\s+/, "").html_safe # the templates' indentation was a tenth of an answer
    # A CSRF token differs on every render.
    version ||= [ attributes, data, content.gsub(/name="authenticity_token" value="[^"]*"/, "") ]
    version = Digest::SHA256.hexdigest(version.to_json).first(12)
    html = content_tag(element, content, id:, data: { **data, part: version }, **attributes)
    @page_parts[id] = Part.new(html:, version:, inner: @page_parts.keys - before)
    html
  end

  # { id => HTML } of the parts that differ from `versions` ({ id => version }), less those inside another one sent.
  def changed_page_parts(versions)
    changed = @page_parts.reject { |id, part| versions[id] == part.version }
    changed.except(*changed.values.flat_map(&:inner)).transform_values(&:html)
  end
end
