require "test_helper"

class GeocodeTest < ActiveSupport::TestCase
  test "a hit returns the coordinates" do
    with_stub(Geocode, :body, '[{"lat":"-25.4243","lon":"-49.2740"}]') do
      assert_equal [ -25.4243, -49.2740 ], Geocode.coordinates("Rua Trajano Reis, 336")
    end
  end

  test "no hit returns nothing" do
    with_stub(Geocode, :body, "[]") { assert_nil Geocode.coordinates("somewhere") }
  end

  test "a failed request returns nothing" do
    with_stub(Geocode, :body, nil) { assert_nil Geocode.coordinates("somewhere") }
  end

  test "an unreadable body returns nothing" do
    with_stub(Geocode, :body, "<html>blocked</html>") { assert_nil Geocode.coordinates("somewhere") }
  end

  test "a known position confines the search to the hawker's area" do
    query = Geocode.query("somewhere", Position.new(latitude: -25.4289, longitude: -49.27))
    box = query[:viewbox].split(",").map(&:to_f)

    assert_equal 1, query[:bounded]
    assert_in_delta(-49.42, box[0])
    assert_in_delta(-25.2789, box[1])
    assert_in_delta(-49.12, box[2])
    assert_in_delta(-25.5789, box[3])
  end
end
