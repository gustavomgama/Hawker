require "test_helper"
require "turbo/broadcastable/test_helper"

class StopTest < ActiveSupport::TestCase
  include Turbo::Broadcastable::TestHelper
  include ActiveJob::TestHelper

  test "a request without a pin is sent for geocoding" do
    profile.go_online!

    assert_enqueued_with(job: PinStopJob) do
      Stop.request!(customer_name: "Ana", address: "Rua Trajano Reis, 336")
    end
  end

  test "a request that carries a pin is not sent for geocoding" do
    profile.go_online!

    assert_no_enqueued_jobs(only: PinStopJob) do
      Stop.request!(customer_name: "Ana", address: "Rua Trajano Reis, 336", latitude: -25.4243, longitude: -49.2740)
    end
  end

  test "broadcasts the customer's card when the stop changes" do
    profile.go_online!
    stop = Stop.request!(customer_name: "Ana", address: "Rua A 10")

    stream = capture_turbo_stream_broadcasts("stop_#{stop.id}") { stop.accept! }

    assert_equal 1, stream.size
    assert_equal "replace", stream.first["action"]
    assert_equal "stop-card", stream.first["target"]
    assert_match(/id="stop-card"/, stream.first.at("template").inner_html)
  end

  test "rebroadcasts the route's cards because a fulfilment moves the stops ahead" do
    profile.go_online!
    ahead = Stop.request!(customer_name: "Bia", address: "Rua B 20")
    mine = Stop.request!(customer_name: "Ana", address: "Rua A 10")
    ahead.accept!
    mine.accept!
    ahead.arrive!

    assert_turbo_stream_broadcasts "stop_#{mine.id}" do
      ahead.fulfill!
    end
  end

  test "cannot request a stop while the hawker is offline" do
    assert_raises(Stop::Unavailable) do
      Stop.request!(customer_name: "Ana", address: "Rua A 10")
    end

    assert_equal 0, Stop.count
  end

  test "a paused hawker still takes requests and keeps the route" do
    profile.go_online!
    accepted = Stop.request!(customer_name: "Ana", address: "Rua A 10")
    accepted.accept!
    profile.pause!

    requested = Stop.request!(customer_name: "Bruno", address: "Rua B 20")

    assert_predicate requested, :persisted?
    assert_equal "requested", requested.status
    assert_equal [ accepted ], Stop.on_route.to_a
  end

  test "a new request reaches the hawker workspace without a reload" do
    profile.go_online!

    streams = capture_turbo_stream_broadcasts("hawker_workspace") do
      Stop.request!(customer_name: "Ana", address: "Rua A 10")
    end

    assert_equal 1, streams.size
    assert_equal "replace", streams.first["action"]
    assert_equal "workspace", streams.first["target"]
    assert_includes streams.first.at("template").inner_html, "Rua A 10"
    assert_includes streams.first.at("template").inner_html, "1 waiting"
    assert_match(/id="workspace"/, streams.first.at("template").inner_html)
  end

  test "accepting reaches a hawker screen left open on a second device" do
    profile.go_online!
    stop = Stop.request!(customer_name: "Ana", address: "Rua A 10")

    streams = capture_turbo_stream_broadcasts("hawker_workspace") { stop.accept! }

    assert_equal 1, streams.size
    assert_equal "replace", streams.first["action"]
    assert_equal "workspace", streams.first["target"]
    assert_includes streams.first.at("template").inner_html, "0 waiting"
    assert_includes streams.first.at("template").inner_html, "1 on the route"
  end

  test "the route shows who the stop is for" do
    profile.go_online!
    stop = Stop.request!(customer_name: "Ana", address: "Rua A 10")

    streams = capture_turbo_stream_broadcasts("hawker_workspace") { stop.accept! }

    template = streams.first.at("template").inner_html
    assert_includes template, "Rua A 10"
    assert_includes template, "Ana"
  end

  test "accepting appends a stop to the route order" do
    profile.go_online!

    first = Stop.request!(customer_name: "Ana", address: "Rua A 10")
    second = Stop.request!(customer_name: "Bia", address: "Rua B 20")

    assert_equal "requested", first.status
    assert_nil first.sequence

    first.accept!
    second.accept!

    assert_equal 1, first.reload.sequence
    assert_equal 2, second.reload.sequence
  end

  test "accepting places a stop where the detour is shortest" do
    profile.go_online!
    Position.create!(latitude: -25.4289, longitude: -49.2700)

    far = Stop.request!(customer_name: "Faria", address: "Rua Far", latitude: -25.4289, longitude: -49.2800)
    far.accept!
    near = Stop.request!(customer_name: "Neves", address: "Rua Near", latitude: -25.4289, longitude: -49.2750)
    near.accept!

    assert_equal [ near.id, far.id ], Stop.on_route.pluck(:id)
    assert_equal [ 1, 2 ], Stop.on_route.pluck(:sequence)
  end

  test "accepting appends a stop that lies past the whole route" do
    profile.go_online!
    Position.create!(latitude: -25.4289, longitude: -49.2700)

    first = Stop.request!(customer_name: "Ana", address: "Rua A", latitude: -25.4289, longitude: -49.2750)
    first.accept!
    beyond = Stop.request!(customer_name: "Bia", address: "Rua B", latitude: -25.4289, longitude: -49.2900)
    beyond.accept!

    assert_equal [ first.id, beyond.id ], Stop.on_route.pluck(:id)
  end

  test "a waiting request says how many kilometres it would add to the route" do
    profile.go_online!
    Position.create!(latitude: 0, longitude: 0)
    Stop.request!(customer_name: "Ana", address: "Rua A", latitude: 0, longitude: 0.01).accept!
    Stop.request!(customer_name: "Bo", address: "Rua B", latitude: 0, longitude: 0.03).accept!
    request = Stop.request!(customer_name: "Bia", address: "Rua C", latitude: 0.01, longitude: 0.02)

    assert_equal 1.0, request.detour_km(Stop.on_route.to_a)
  end

  test "a request has no detour to report without a pin or without a position" do
    profile.go_online!
    request = Stop.request!(customer_name: "Ana", address: "Rua A", latitude: 0.01, longitude: 0.005)

    assert_nil request.detour_km(Stop.on_route.to_a)

    Position.create!(latitude: 0, longitude: 0)
    unpinned = Stop.request!(customer_name: "Bia", address: "Rua B")

    assert_nil unpinned.detour_km(Stop.on_route.to_a)
  end

  test "a waiting request draws the legs it would add to the route" do
    profile.go_online!
    Position.create!(latitude: 0, longitude: 0)
    Stop.request!(customer_name: "Ana", address: "Rua A", latitude: 0, longitude: 0.01).accept!
    Stop.request!(customer_name: "Bo", address: "Rua B", latitude: 0, longitude: 0.03).accept!
    request = Stop.request!(customer_name: "Bia", address: "Rua C", latitude: 0.01, longitude: 0.02)

    assert_equal [ [ 0.0, 0.01 ], [ 0.01, 0.02 ], [ 0.0, 0.03 ] ], request.detour_points(Stop.on_route.to_a)
  end

  test "a request past the end of the route draws a single leg" do
    profile.go_online!
    Position.create!(latitude: 0, longitude: 0)
    Stop.request!(customer_name: "Ana", address: "Rua A", latitude: 0, longitude: 0.01).accept!
    beyond = Stop.request!(customer_name: "Bo", address: "Rua B", latitude: 0, longitude: 0.03)

    assert_equal [ [ 0.0, 0.01 ], [ 0.0, 0.03 ] ], beyond.detour_points(Stop.on_route.to_a)
  end

  test "a request draws no legs without a pin or without a position" do
    profile.go_online!
    request = Stop.request!(customer_name: "Ana", address: "Rua A", latitude: 0.01, longitude: 0.005)

    assert_nil request.detour_points(Stop.on_route.to_a)

    Position.create!(latitude: 0, longitude: 0)
    unpinned = Stop.request!(customer_name: "Bia", address: "Rua B")

    assert_nil unpinned.detour_points(Stop.on_route.to_a)
  end

  test "the workspace carries the proposed legs of every pinned request" do
    profile.go_online!
    Position.create!(latitude: 0, longitude: 0)
    Stop.request!(customer_name: "Ana", address: "Rua A", latitude: 0, longitude: 0.01).accept!
    bo = Stop.request!(customer_name: "Bo", address: "Rua B", latitude: 0.02, longitude: 0.01)
    bia = Stop.request!(customer_name: "Bia", address: "Rua C", latitude: -0.02, longitude: 0.01)
    Stop.request!(customer_name: "Caio", address: "Rua D")

    proposals = Stop.workspace_locals[:proposals]

    assert_equal 2, proposals.size
    assert_equal [ bo.id, bia.id ].sort, proposals.map { |proposal| proposal[:id] }.sort
  end

  test "a stop without a pin lands at the end of the route" do
    profile.go_online!
    Position.create!(latitude: -25.4289, longitude: -49.2700)

    pinned = Stop.request!(customer_name: "Ana", address: "Rua A", latitude: -25.4289, longitude: -49.2900)
    pinned.accept!
    unpinned = Stop.request!(customer_name: "Bia", address: "Rua B")
    unpinned.accept!

    assert_equal [ pinned.id, unpinned.id ], Stop.on_route.pluck(:id)
  end

  test "accepting moves a requested stop to accepted" do
    profile.go_online!
    stop = Stop.request!(customer_name: "Ana", address: "Rua A 10")

    stop.accept!

    assert_equal "accepted", stop.status
    assert_not_nil stop.accepted_at
  end

  test "a stop cannot be accepted twice" do
    profile.go_online!
    stop = Stop.request!(customer_name: "Ana", address: "Rua A 10")
    stop.accept!

    assert_raises(Stop::InvalidTransition) { stop.accept! }
  end

  test "declining a requested stop ends it" do
    profile.go_online!
    stop = Stop.request!(customer_name: "Ana", address: "Rua A 10")

    stop.decline!

    assert_equal "declined", stop.status
  end

  test "arriving and fulfilling complete the stop" do
    profile.go_online!
    stop = Stop.request!(customer_name: "Ana", address: "Rua A 10")
    stop.accept!
    stop.arrive!
    stop.fulfill!

    assert_equal "fulfilled", stop.status
    assert_not_nil stop.arrived_at
  end

  test "fulfilling a stop closes the gap in the route numbers" do
    profile.go_online!
    first, = %w[A B C].map { |name| Stop.request!(customer_name: "Ana #{name}", address: "Rua #{name}").tap(&:accept!) }

    first.arrive!
    first.fulfill!

    assert_equal [ 1, 2 ], Stop.on_route.pluck(:sequence)
  end

  test "dropping a stop closes the gap in the route numbers" do
    profile.go_online!
    stops = %w[A B C].map { |name| Stop.request!(customer_name: "Ana #{name}", address: "Rua #{name}").tap(&:accept!) }

    stops[1].drop!

    assert_equal [ 1, 2 ], Stop.on_route.pluck(:sequence)
  end

  test "two stops on the route cannot share a sequence" do
    profile.go_online!
    first = Stop.request!(customer_name: "Ana", address: "Rua A 10")
    first.accept!
    second = Stop.request!(customer_name: "Bia", address: "Rua B 20")

    assert_raises(ActiveRecord::RecordNotUnique) do
      second.update_columns(status: "accepted", sequence: first.reload.sequence)
    end
  end

  test "a stop read without its customer preloaded refuses to guess" do
    profile.go_online!
    Stop.request!(customer_name: "Ana", address: "Rua A 10")

    assert_raises(ActiveRecord::StrictLoadingViolationError) { Stop.first.customer }
  end

  test "the workspace reads every stop's customer without a query per stop" do
    profile.go_online!
    3.times { |i| Stop.request!(customer_name: "Ana #{i}", address: "Rua #{i}") }
    Stop.requested.each(&:accept!)

    ActiveRecord::Base.uncached do
      queries = Prosopite.n_plus_one_queries do
        Stop.workspace_locals[:requests].each { |stop| stop.customer.name }
        Stop.workspace_locals[:route].each { |stop| stop.customer.name }
      end

      assert_empty queries
    end
  end

  test "the database refuses a status the model cannot produce" do
    profile.go_online!
    stop = Stop.request!(customer_name: "Ana", address: "Rua A 10")

    assert_raises(ActiveRecord::StatementInvalid) do
      ActiveRecord::Base.transaction(requires_new: true) { stop.update_columns(status: "teleported") }
    end

    assert_equal "requested", stop.reload.status
  end

  test "a stop cannot skip ahead or move twice" do
    profile.go_online!
    requested = Stop.request!(customer_name: "Ana", address: "Rua A 10")
    accepted = Stop.request!(customer_name: "Bo", address: "Rua B 20")
    accepted.accept!
    arrived = Stop.request!(customer_name: "Caio", address: "Rua C 30")
    arrived.accept!
    arrived.arrive!

    assert_raises(Stop::InvalidTransition) { requested.arrive! }
    assert_raises(Stop::InvalidTransition) { requested.fulfill! }
    assert_raises(Stop::InvalidTransition) { requested.drop! }
    assert_raises(Stop::InvalidTransition) { accepted.void! }
    assert_raises(Stop::InvalidTransition) { accepted.decline! }
    assert_raises(Stop::InvalidTransition) { accepted.fulfill! }
    assert_raises(Stop::InvalidTransition) { arrived.accept! }
    assert_raises(Stop::InvalidTransition) { arrived.decline! }

    assert_equal %w[requested accepted arrived], [ requested, accepted, arrived ].map { |stop| stop.reload.status }
  end

  test "a request keeps the coordinates the customer dropped" do
    profile.go_online!

    stop = Stop.request!(customer_name: "Ana", address: "Rua A 10", latitude: -25.4289, longitude: -49.2717)

    assert_equal BigDecimal("-25.4289"), stop.reload.latitude
    assert_equal BigDecimal("-49.2717"), stop.longitude
  end

  test "a request without a pin keeps working" do
    profile.go_online!

    stop = Stop.request!(customer_name: "Ana", address: "Rua A 10")

    assert_nil stop.reload.latitude
    assert_nil stop.longitude
  end

  test "half a pin or one off the map is refused" do
    profile.go_online!

    assert_raises(ActiveRecord::RecordInvalid) do
      Stop.request!(customer_name: "Ana", address: "Rua A 10", latitude: -25.4289)
    end

    assert_raises(ActiveRecord::RecordInvalid) do
      Stop.request!(customer_name: "Ana", address: "Rua A 10", latitude: 91, longitude: -49.2717)
    end

    assert_equal 0, Stop.count
    assert_equal 0, Customer.count
  end

  test "the database refuses the coordinates the model cannot produce" do
    profile.go_online!
    stop = Stop.request!(customer_name: "Ana", address: "Rua A 10", latitude: -25.4289, longitude: -49.2717)

    assert_raises(ActiveRecord::StatementInvalid) do
      ActiveRecord::Base.transaction(requires_new: true) { stop.update_columns(latitude: 91) }
    end

    assert_raises(ActiveRecord::StatementInvalid) do
      ActiveRecord::Base.transaction(requires_new: true) { stop.update_columns(longitude: nil) }
    end

    assert_equal BigDecimal("-25.4289"), stop.reload.latitude
  end

  test "estimates minutes away from the hawker's position" do
    profile.go_online!
    Position.create!(latitude: 0, longitude: 0)
    stop = Stop.request!(customer_name: "Ana", address: "Rua A 10", latitude: 0, longitude: 0.009)
    stop.accept!

    assert_equal 10, stop.eta_minutes
  end

  test "keeps a stop underfoot at the five minute floor" do
    profile.go_online!
    Position.create!(latitude: 0, longitude: 0)
    stop = Stop.request!(customer_name: "Ana", address: "Rua A 10", latitude: 0, longitude: 0)
    stop.accept!

    assert_equal 5, stop.eta_minutes
  end

  test "counts the stops ahead on the way to a stop" do
    profile.go_online!
    Position.create!(latitude: 0, longitude: 0)
    ahead = Stop.request!(customer_name: "Bia", address: "Rua B 20", latitude: 0, longitude: 0.009)
    mine = Stop.request!(customer_name: "Ana", address: "Rua A 10", latitude: 0, longitude: 0.018)
    ahead.accept!
    mine.accept!

    assert_equal 15, mine.reload.eta_minutes
  end

  test "computes every estimate on the route in one pass" do
    profile.go_online!
    Position.create!(latitude: 0, longitude: 0)
    ahead = Stop.request!(customer_name: "Bia", address: "Rua B 20", latitude: 0, longitude: 0.009)
    mine = Stop.request!(customer_name: "Ana", address: "Rua A 10", latitude: 0, longitude: 0.018)
    unpinned = Stop.request!(customer_name: "Caio", address: "Rua C 30")
    ahead.accept!
    mine.accept!
    unpinned.accept!

    minutes = Stop.eta_minutes_from(HawkerProfile.instance.last_position)

    assert_equal({ ahead.id => 10, mine.id => 15 }, minutes)
    assert_equal minutes[mine.id], mine.eta_minutes
    assert_empty Stop.eta_minutes_from(nil)
  end

  test "the workspace carries the estimate to every pinned stop" do
    profile.go_online!
    Position.create!(latitude: 0, longitude: 0)
    ahead = Stop.request!(customer_name: "Bia", address: "Rua B 20", latitude: 0, longitude: 0.009)
    mine = Stop.request!(customer_name: "Ana", address: "Rua A 10", latitude: 0, longitude: 0.018)
    Stop.request!(customer_name: "Caio", address: "Rua C 30")
    ahead.accept!
    mine.accept!

    assert_equal({ ahead.id => 10, mine.id => 15 }, Stop.workspace_locals[:etas])
  end

  test "gives no estimate without a position or a pin" do
    profile.go_online!
    pinned = Stop.request!(customer_name: "Ana", address: "Rua A 10", latitude: 0, longitude: 0.009)
    pinned.accept!

    assert_nil pinned.eta_minutes

    Position.create!(latitude: 0, longitude: 0)
    unpinned = Stop.request!(customer_name: "Bia", address: "Rua B 20")
    unpinned.accept!

    assert_nil unpinned.eta_minutes
  end
end
