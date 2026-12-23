require "test_helper"

# Colours live once in application.css's @theme (PR #106 review, #116); everything under app/ names them.
class ThemeColoursTest < ActiveSupport::TestCase
  # (?!\h), not \b: in Tailwind values a colour runs into an underscore (#7f1d1d_0_5px).
  HEX = /(?<![&0-9A-Za-z])#(?:\h{8}|\h{6}|\h{4}|\h{3})(?!\h)/
  STYLESHEET = "app/assets/tailwind/application.css"

  test "no hard-coded hex colours outside the theme" do
    hits = source_lines.filter_map do |where, line|
      # Each Driver saves a PALETTE hex in the database, so PALETTE must stay hex (no migration, #116).
      next if where.start_with?("app/models/driver.rb") && line.include?("PALETTE =")
      # JSON can't name a CSS variable, so the manifest repeats the page colour, and only that one.
      next if where.start_with?("app/views/pwa/manifest.json.erb") && line.scan(HEX) == [ theme["page"] ]
      where if line.match?(HEX)
    end
    assert_empty hits, "Name the colour in application.css's @theme instead"
  end

  test "no raw rgb or hsl colours" do
    hits = source_lines.filter_map { |where, line| where if line.match?(/(?<![A-Za-z])(?:rgba?|hsla?)\(/) }
    assert_empty hits, "Use a theme colour, with color-mix or a Tailwind /NN for transparency"
  end

  test "no two theme names hold the same hex" do
    duplicates = hex_entries.group_by { |_, hex| hex }.values.select { |names| names.size > 1 }
    assert_empty duplicates, "Alias a role name with var() instead of repeating the hex"
  end

  test "every theme colour is used somewhere under app/, except the Driver palette" do
    text = source_lines.map(&:last).join.gsub(/--color-[\w-]+:/, "")
    palette = hex_entries.select { |_, hex| hex.in?(Driver::PALETTE) }.map(&:first)
    unused = (theme.keys - palette).reject { |name| text.match?(/-#{Regexp.escape(name)}(?![\w-])/) }
    assert_empty unused, "Delete theme colours nothing uses"
  end

  test "every Driver palette colour is in the theme" do
    assert_empty Driver::PALETTE - hex_entries.map(&:last)
  end

  private

  def theme_block = File.read(Rails.root.join(STYLESHEET))[/@theme \{.*?\n\}/m]

  def theme = theme_block.scan(/--color-([\w-]+):\s*([^;]+);/).to_h

  def hex_entries
    theme.filter_map do |name, value|
      next unless value.match?(HEX)
      hex = value.downcase
      [ name, hex.size == 4 ? hex.gsub(/\h/) { it * 2 } : hex ]
    end
  end

  def source_lines
    Dir[Rails.root.join("app/**/*.{erb,rb,js,css}")].reject { it.include?("app/assets/builds/") }.flat_map do |file|
      path = file.delete_prefix("#{Rails.root}/")
      text = File.read(file)
      text = text.sub(theme_block, "") if path == STYLESHEET
      text.lines.each_with_index.map { |line, i| [ "#{path}:#{i + 1}", line ] }
    end
  end
end
