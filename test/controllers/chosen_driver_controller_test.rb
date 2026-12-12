require "test_helper"

class ChosenDriverControllerTest < ActionDispatch::IntegrationTest
  test "remembers this browser's Driver per Race" do
    patch race_chosen_driver_url(races(:one)), params: { driver_id: drivers(:one).id }
    assert_redirected_to race_stints_url(races(:one))

    get race_stints_url(races(:one))
    assert_select "#driver_id option[selected]", "Alex"
    get race_stints_url(races(:two))
    assert_select "#driver_id option[selected]", 0 # "Just looking"
  end

  test "a Driver of another Race is just looking" do
    patch race_chosen_driver_url(races(:one)), params: { driver_id: drivers(:two).id }

    get race_stints_url(races(:one))
    assert_select "#driver_id option[selected]", 0 # "Just looking"
  end
end
