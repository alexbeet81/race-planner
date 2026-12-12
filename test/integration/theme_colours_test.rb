require "test_helper"

# Colours live in application.css's @theme (PR #106 review); views, helpers and JS name them.
class ThemeColoursTest < ActiveSupport::TestCase
  test "no hard-coded hex colours outside the theme" do
    files = Dir[Rails.root.join("app/{views,helpers,javascript}/**/*.{erb,rb,js}")]
    # (?!\h), not \b: in Tailwind values a colour runs into an underscore (#7f1d1d_0_5px).
    hits = files.flat_map do |file|
      File.readlines(file).each_with_index.filter_map do |line, i|
        "#{file.delete_prefix("#{Rails.root}/")}:#{i + 1}" if line.match?(/(?<![&0-9A-Za-z])#(\h{8}|\h{6}|\h{4}|\h{3})(?!\h)/)
      end
    end
    assert_empty hits, "Name the colour in application.css's @theme instead"
  end
end
