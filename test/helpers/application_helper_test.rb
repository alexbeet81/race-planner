require "test_helper"

class ApplicationHelperTest < ActionView::TestCase
  test "icon inlines the SVG, hidden from screen readers, with the given classes" do
    html = icon("tyre", "size-[18px] text-yellow-400")
    assert_match %r{\A<!--.*-->\s*<svg aria-hidden="true" class="size-\[18px\] text-yellow-400" }m, html
    assert_predicate html, :html_safe?
  end
end
