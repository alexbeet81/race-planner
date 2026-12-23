# Answers the Availability page with only the parts of it that changed, as Turbo Streams.
module AvailabilityParts
  private

  # What that page shows, sent with its saves (availability_parts_controller): `choices` from its URL, the selected
  # `stint`, and its `parts`' versions. nil for any other page.
  def availability_page
    @availability_page ||= JSON.parse(request.headers["X-Availability-Page"].presence || "null")
  rescue JSON::ParserError
    nil
  end

  # `undo:` replaces the Undo toast (nil removes it); without it the toast is left alone.
  def render_changed_parts(**locals)
    @lanes = AvailabilityLanes.new(@race.reload, chosen_driver:, params: availability_page["choices"].to_h.with_indifferent_access,
                                   stint: availability_page["stint"])
    render "driver_availabilities/parts", formats: :turbo_stream, locals: { versions: availability_page["parts"].to_h, **locals }
  end
end
