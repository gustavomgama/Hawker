require "test_helper"
require "turbo/broadcastable/test_helper"

class PositionTest < ActiveSupport::TestCase
  include Turbo::Broadcastable::TestHelper

  test "the database refuses a coordinate outside the range the model allows" do
    position = Position.create!(latitude: -25.4284, longitude: -49.2733)

    assert_raises(ActiveRecord::StatementInvalid) do
      ActiveRecord::Base.transaction(requires_new: true) { position.update_columns(latitude: 91) }
    end

    assert_raises(ActiveRecord::StatementInvalid) do
      ActiveRecord::Base.transaction(requires_new: true) { position.update_columns(longitude: 181) }
    end

    assert_equal(-25.4284, position.reload.latitude.to_f)
  end

  test "a new position moves the customer's pin without reloading the page" do
    profile.go_online!

    streams = capture_turbo_stream_broadcasts("hawker_profile") do
      Position.create!(latitude: -25.4284, longitude: -49.2733)
    end

    assert_equal %w[hawker-fix map-waiting], streams.map { |stream| stream["target"] }
    assert_equal %w[replace replace], streams.map { |stream| stream["action"] }
    assert_includes streams.first.at("template").inner_html, "-25.4284"
    assert_includes streams.last.at("template").inner_html, "map-canvas"
  end

  test "a new position refreshes the estimate on the route's cards" do
    profile.go_online!
    Position.create!(latitude: 0, longitude: 0)
    stop = Stop.request!(customer_name: "Ana", address: "Rua A 10", latitude: 0, longitude: 0.009)
    stop.accept!

    streams = capture_turbo_stream_broadcasts("stop_#{stop.id}") { Position.create!(latitude: 0, longitude: 0.002) }

    assert_equal 1, streams.size
    assert_includes streams.first.at("template").inner_html, "About 5 min away"
  end

  test "a position that leaves every estimate where it was replaces no card" do
    profile.go_online!
    Position.create!(latitude: 0, longitude: 0)
    stop = Stop.request!(customer_name: "Ana", address: "Rua A 10", latitude: 0, longitude: 0.009)
    stop.accept!

    assert_equal 10, stop.eta_minutes
    assert_empty capture_turbo_stream_broadcasts("stop_#{stop.id}") { Position.create!(latitude: 0, longitude: 0.0005) }
  end

  test "a position that crosses an estimate's bucket replaces that card" do
    profile.go_online!
    Position.create!(latitude: 0, longitude: 0)
    stop = Stop.request!(customer_name: "Ana", address: "Rua A 10", latitude: 0, longitude: 0.009)
    stop.accept!
    Position.create!(latitude: 0, longitude: 0.0005)

    streams = capture_turbo_stream_broadcasts("stop_#{stop.id}") { Position.create!(latitude: 0, longitude: 0.002) }

    assert_equal 1, streams.size
    assert_includes streams.first.at("template").inner_html, "About 5 min away"
  end

  test "a position recorded while not broadcasting reaches no customer" do
    assert_empty capture_turbo_stream_broadcasts("hawker_profile") { Position.create!(latitude: -25.4284, longitude: -49.2733) }

    profile.go_online!
    profile.pause!

    assert_empty capture_turbo_stream_broadcasts("hawker_profile") { Position.create!(latitude: -25.4284, longitude: -49.2733) }
  end
end
