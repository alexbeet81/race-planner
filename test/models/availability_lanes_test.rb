require "test_helper"

class AvailabilityLanesTest < ActiveSupport::TestCase
  setup do
    @race = races(:one)
    @alex = drivers(:one)
    @jo = @race.drivers.create!(name: "Jo", time_zone: "Europe/London")
  end

  def lanes(chosen_driver: nil, **params) = AvailabilityLanes.new(@race, chosen_driver:, params: ActionController::Parameters.new(params))

  test "your lane comes first, then the others by name" do
    assert_equal [ @alex, @jo ], lanes.drivers
    assert_equal [ @jo, @alex ], lanes(chosen_driver: @jo).drivers
  end

  test "the phone edits the Driver in the URL, else You, else the first Driver" do
    assert_equal @jo, lanes(driver_id: @jo.token).editing
    assert_equal @jo, lanes(chosen_driver: @jo).editing
    assert_equal @alex, lanes.editing
  end

  test "the URL's statuses and mode are kept only when valid; an old Stints tool link opens Set Availability" do
    assert_equal [ "blocked", "clear" ], [ lanes(status: "blocked").status, lanes(tool: "clear").tool ]
    assert_equal [ "open", "open" ], [ lanes(status: "bogus").status, lanes(tool: "stints").tool ]
    assert_equal [ true, false, false ], [ lanes(edit: "stints"), lanes(edit: "bogus"), lanes(tool: "stints") ].map(&:editing_stints?)
  end

  test "assigned Stints are counted as the lanes draw them, not ones past the flag" do
    @race.stints.create!(number: 999).update_columns(driver_id: @alex.id)
    assert_equal 1, lanes.assigned_stints
  end

  test "the local clock needs You, since it is your Local Time" do
    assert_equal "local", lanes(chosen_driver: @alex, clock: "local").clock
    assert_nil lanes(clock: "local").clock
  end
end
