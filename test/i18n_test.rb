require "test_helper"
require "i18n/tasks"

class I18nTest < ActiveSupport::TestCase
  setup { @i18n = I18n::Tasks::BaseTask.new }

  test "every key the app asks for is in en.yml" do
    missing = @i18n.missing_keys
    assert_empty missing, "Missing #{missing.leaves.count} keys, run `i18n-tasks missing' to show them"
  end

  test "every key in en.yml is used" do
    unused = @i18n.unused_keys
    assert_empty unused, "#{unused.leaves.count} unused keys, run `i18n-tasks unused' to show them"
  end

  test "a view asking for a missing key raises instead of showing translation missing" do
    error = assert_raises(ActionView::Template::Error) { ApplicationController.render(inline: "<%= t('no.such.key') %>") }
    assert_match "Translation missing: en.no.such.key", error.message
  end
end
