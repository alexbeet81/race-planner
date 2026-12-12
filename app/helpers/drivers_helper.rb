module DriversHelper
  # A Driver's colour for inline styles; grey for a Stint with no Driver.
  def driver_colour(driver) = driver&.colour || "var(--color-no-driver)"
end
