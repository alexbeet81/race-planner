require "test_helper"

class PresetTest < ActiveSupport::TestCase
  test "upcoming Presets first, soonest first; past ones after" do
    at = Time.zone.parse("2027-05-01")
    presets = Preset.all(at)
    upcoming, past = presets.partition { it.next_slot(at) }

    assert_operator upcoming.size, :>, 1
    assert_equal upcoming, presets.first(upcoming.size)
    assert_equal upcoming.map { it.next_slot(at).green_flag_at }.sort, upcoming.map { it.next_slot(at).green_flag_at }
    assert past.all? { it.slots.all? { it.green_flag_at < at } }
  end

  test "every Preset has slots, periods and Car Classes with figures" do
    Preset.all.each do |preset|
      assert preset.slots.any?, preset.key
      assert preset.periods.any?, preset.key
      preset.car_classes.each do |car_class|
        assert_operator car_class.fuel_per_lap, :<, car_class.fuel_tank, "#{preset.key} #{car_class.name}"
        assert_match ReferenceLap::TYPED, car_class.typical_lap
      end
    end
  end

  test "find by key" do
    assert_equal "Le Mans 24", Preset.find("le-mans-24").name
    assert_nil Preset.find("nope")
  end
end
