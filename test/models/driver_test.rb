require "test_helper"

class DriverTest < ActiveSupport::TestCase
  test "new Drivers take the first palette colour their Race isn't using, cycling when all are used" do
    race = races(:one) # already has a Driver in the first colour
    assert_equal Driver::PALETTE[1], race.drivers.create!(name: "B").colour

    (Driver::PALETTE.size - 2).times { race.drivers.create!(name: "x") }
    assert_equal Driver::PALETTE.size, race.drivers.count
    assert_equal Driver::PALETTE[0], race.drivers.create!(name: "Lap two").colour
  end

  test "a chosen colour is kept" do
    assert_equal "#123abc", races(:one).drivers.create!(name: "B", colour: "#123abc").colour
  end

  test "refuses bad input" do
    {
      { name: "" } => [ :name, "can't be blank" ],
      { time_zone: "Mars/Olympus" } => [ :time_zone, "isn't a known time zone" ],
      { colour: "red" } => [ :colour, "must be a colour like #f59e0b" ],
      { max_stints_in_a_row: 0 } => [ :max_stints_in_a_row, "must be greater than or equal to 1" ],
      { max_stints_in_a_row: 1.5 } => [ :max_stints_in_a_row, "must be an integer" ]
    }.each do |attributes, (attribute, message)|
      driver = races(:one).drivers.build(name: "B", **attributes)
      assert_not driver.valid?, "#{attributes} should be invalid"
      assert_includes driver.errors[attribute], message
    end
  end

  test "the Stints limit is optional and the time zone defaults to London" do
    driver = races(:one).drivers.build(name: "B")
    assert driver.valid?
    assert_equal "Europe/London", driver.time_zone
  end
end
