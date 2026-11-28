require "test_helper"
require "turbo/broadcastable/test_helper"

class HawkerProfileTest < ActiveSupport::TestCase
  include Turbo::Broadcastable::TestHelper
  include ActiveJob::TestHelper

  test "starts offline and not broadcasting" do
    assert_not profile.working?
    assert_not profile.broadcasting?
  end

  test "the database refuses an availability the model cannot produce" do
    assert_raises(ActiveRecord::StatementInvalid) do
      ActiveRecord::Base.transaction(requires_new: true) { profile.update_columns(availability: "busy") }
    end

    assert_not profile.reload.working?
  end

  test "the model refuses an availability it cannot produce" do
    assert_not profile.update(availability: "busy")
  end

  test "the model refuses broadcasting while offline" do
    assert_not profile.update(broadcasting: true)
    assert_not profile.reload.broadcasting?
  end

  test "the database refuses broadcasting while offline" do
    assert_raises(ActiveRecord::StatementInvalid) do
      ActiveRecord::Base.transaction(requires_new: true) { profile.update_columns(broadcasting: true) }
    end

    assert_not profile.reload.broadcasting?
  end

  test "going online starts broadcasting" do
    profile.go_online!

    assert profile.working?
    assert profile.broadcasting?
  end

  test "going offline voids requested stops" do
    profile.go_online!
    stop = Stop.request!(customer_name: "Ana", address: "Rua A 10")

    profile.go_offline!

    assert_equal "voided", stop.reload.status
  end

  test "going offline drops accepted stops" do
    profile.go_online!
    stop = Stop.request!(customer_name: "Ana", address: "Rua A 10")
    stop.accept!

    profile.go_offline!

    assert_equal "dropped", stop.reload.status
  end

  test "going offline clears the route order" do
    profile.go_online!
    first = Stop.request!(customer_name: "Ana", address: "Rua A 10")
    second = Stop.request!(customer_name: "Bia", address: "Rua B 20")
    first.accept!
    second.accept!

    profile.go_offline!

    assert_nil first.reload.sequence
    assert_nil second.reload.sequence
  end

  test "pausing keeps accepted stops on the route" do
    profile.go_online!
    stop = Stop.request!(customer_name: "Ana", address: "Rua A 10")
    stop.accept!

    profile.pause!

    assert_not profile.broadcasting?
    assert profile.working?
    assert_equal "accepted", stop.reload.status
  end

  test "going online broadcasts the customer stall" do
    stream = capture_turbo_stream_broadcasts("hawker_profile") { profile.go_online! }

    assert_equal 1, stream.size
    assert_equal "replace", stream.first["action"]
    assert_equal "stall", stream.first["target"]
  end

  test "going offline broadcasts the customer stall" do
    profile.go_online!

    assert_turbo_stream_broadcasts "hawker_profile" do
      profile.go_offline!
    end
  end

  test "going offline broadcasts the hawker screen so a tab open elsewhere stops offering voided stops" do
    profile.go_online!

    stream = capture_turbo_stream_broadcasts("hawker_screen") { profile.go_offline! }

    assert_equal 1, stream.size
    assert_equal "replace", stream.first["action"]
    assert_equal "screen", stream.first["target"]
  end

  test "going offline does not broadcast a workspace the screen is losing" do
    profile.go_online!
    Stop.request!(customer_name: "Ana", address: "Rua A 10")

    assert_empty capture_turbo_stream_broadcasts("hawker_workspace") { profile.go_offline! }
  end

  test "going offline discards every recorded position" do
    profile.go_online!
    Position.create!(latitude: -25.4284, longitude: -49.2733)

    assert_enqueued_jobs 1, only: PrunePositionsJob do
      profile.go_offline!
    end
    perform_enqueued_jobs

    assert_empty Position.all
  end

  test "pausing replaces the live region only, so a request being typed survives" do
    profile.go_online!

    paused = capture_turbo_stream_broadcasts("hawker_profile") { profile.pause! }
    resumed = capture_turbo_stream_broadcasts("hawker_profile") { profile.resume! }

    assert_equal [ "live" ], paused.map { |message| message["target"] }
    assert_equal [ "live" ], resumed.map { |message| message["target"] }
  end

  test "pausing broadcasts the hawker screen so a tab open elsewhere stops offering Pause" do
    profile.go_online!

    stream = capture_turbo_stream_broadcasts("hawker_screen") { profile.pause! }

    assert_equal 1, stream.size
    assert_equal "replace", stream.first["action"]
    assert_equal "screen", stream.first["target"]
  end
end
