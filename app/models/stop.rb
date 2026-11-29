class Stop < ApplicationRecord
  class Unavailable < StandardError; end
  class InvalidTransition < StandardError; end

  STATUSES = %w[requested accepted arrived fulfilled declined expired voided dropped].freeze
  ON_ROUTE = %w[accepted arrived].freeze
  PACE_KM_PER_HOUR = 10
  KM_PER_DEGREE = 111.0

  belongs_to :customer, strict_loading: true

  validates :address, presence: true
  validates :status, inclusion: { in: STATUSES }
  validates :latitude, numericality: { greater_than_or_equal_to: -90, less_than_or_equal_to: 90 }, allow_nil: true
  validates :longitude, numericality: { greater_than_or_equal_to: -180, less_than_or_equal_to: 180 }, allow_nil: true
  validate :location_paired

  scope :requested, -> { where(status: "requested") }
  scope :on_route, -> { where(status: ON_ROUTE).order(:sequence) }

  after_commit :broadcast_changes, if: -> { previously_new_record? || saved_change_to_status? || saved_change_to_latitude? }
  after_commit :pin_missing_coordinates, on: :create, if: -> { latitude.nil? || longitude.nil? }

  def self.workspace_locals
    last_position = HawkerProfile.instance.last_position
    route = on_route.includes(:customer)
    requests = requested.includes(:customer).order(:created_at)
    route_stops = route.to_a
    etas = eta_minutes_from(last_position, route_stops)
    detours = {}
    proposals = []
    requests.each do |stop|
      detours[stop.id] = stop.detour_km(route_stops, last_position)
      points = stop.detour_points(route_stops, last_position)
      proposals << { id: stop.id, points: points } if points
    end
    { requests: requests, route: route, last_position: last_position, detours: detours, proposals: proposals, etas: etas }
  end

  def self.eta_minutes_from(position, stops = on_route)
    minutes = {}
    return minutes if position.nil?

    previous = position
    km = 0.0
    stops.each do |stop|
      next if stop.latitude.nil? || stop.longitude.nil?

      km += km_between(previous, stop)
      minutes[stop.id] = [ (km / PACE_KM_PER_HOUR * 12).ceil * 5, 5 ].max
      previous = stop
    end
    minutes
  end

  def self.km_between(from, to)
    Math.sqrt(leg_distance(from, to)) * KM_PER_DEGREE
  end

  def self.leg_distance(from, to)
    across = (to.longitude.to_f - from.longitude.to_f) * Math.cos(from.latitude.to_f * Math::PI / 180)
    along = to.latitude.to_f - from.latitude.to_f
    across * across + along * along
  end

  def self.request!(customer_name:, address:, latitude: nil, longitude: nil)
    raise Unavailable, "the hawker is not working" unless HawkerProfile.instance.working?

    transaction do
      create!(customer: Customer.create!(name: customer_name), address: address, latitude: latitude, longitude: longitude)
    end
  end

  def accept!
    ensure_status!("requested")

    transaction do
      self.status = "accepted"
      self.accepted_at = Time.current
      save!
      place_on_route!
    end
  end

  def decline!
    ensure_status!("requested")
    update!(status: "declined")
  end

  def arrive!
    ensure_status!("accepted")
    update!(status: "arrived", arrived_at: Time.current)
  end

  def fulfill!
    ensure_status!("arrived")

    transaction do
      update!(status: "fulfilled")
      renumber(Stop.on_route.to_a)
    end
  end

  def void!
    ensure_status!("requested")
    update!(status: "voided")
  end

  def drop!
    ensure_status!(*ON_ROUTE)

    transaction do
      update!(status: "dropped", sequence: nil)
      renumber(Stop.on_route.to_a)
    end
  end

  def stops_ahead
    return 0 if sequence.nil?

    Stop.on_route.where("sequence < ?", sequence).count
  end

  def eta_minutes
    return if sequence.nil?

    Stop.eta_minutes_from(HawkerProfile.instance.last_position)[id]
  end

  def detour_km(route, start = HawkerProfile.instance.last_position)
    legs = detour_legs(route, start)
    return if legs.nil?

    before, after = legs
    extra = Stop.km_between(before, self)
    extra += Stop.km_between(self, after) - Stop.km_between(before, after) if after

    (extra * 10).ceil / 10.0
  end

  def detour_points(route, start = HawkerProfile.instance.last_position)
    before, after = detour_legs(route, start)
    return if before.nil?

    [ before, self, after ].compact.map { |point| [ point.latitude.to_f, point.longitude.to_f ] }
  end

  def broadcast_stop_card
    broadcast_replace_to "stop_#{id}", target: "stop-card", partial: "home/stop", locals: { stop: self }
  end

  private

  def place_on_route!
    ordered = Stop.on_route.where.not(id: id).to_a
    ordered.insert(insertion_index(ordered), self)
    renumber(ordered)
  end

  def renumber(ordered)
    ordered.each_with_index { |stop, index| stop.update_column(:sequence, -(index + 1)) }
    ordered.each_with_index { |stop, index| stop.update_column(:sequence, index + 1) }
  end

  def detour_legs(route, start)
    return if latitude.nil? || longitude.nil? || start.nil?

    index = insertion_index(route, start)
    before = route.first(index).reverse.find { |stop| stop.latitude && stop.longitude } || start
    after = route.drop(index).find { |stop| stop.latitude && stop.longitude }

    [ before, after ]
  end

  def insertion_index(route, start = HawkerProfile.instance.last_position)
    return route.size unless latitude && longitude
    return route.size if start.nil?

    previous = start
    best_index = route.size
    best_cost = nil
    route.each_with_index do |stop, index|
      next unless stop.latitude && stop.longitude

      cost = detour(previous, stop)
      if best_cost.nil? || cost < best_cost
        best_index = index
        best_cost = cost
      end
      previous = stop
    end

    tail = Stop.leg_distance(previous, self)
    return route.size if best_cost.nil? || tail < best_cost

    best_index
  end

  def detour(from, to)
    return Stop.leg_distance(from, self) if to.nil?

    Stop.leg_distance(from, self) + Stop.leg_distance(self, to) - Stop.leg_distance(from, to)
  end

  def location_paired
    return if latitude.nil? == longitude.nil?

    errors.add(:base, "a stop needs both coordinates or neither")
  end

  def broadcast_changes
    broadcast_stop_card
    Stop.on_route.where.not(id: id).each(&:broadcast_stop_card)
    broadcast_workspace
  end

  def pin_missing_coordinates
    PinStopJob.perform_later(self)
  end

  def broadcast_workspace
    return unless HawkerProfile.instance.working?

    broadcast_replace_to "hawker_workspace", target: "workspace", partial: "hawkers/workspace", locals: self.class.workspace_locals
  end

  def ensure_status!(*allowed)
    return if allowed.include?(status)

    raise InvalidTransition, "cannot move a #{status} stop to this state"
  end
end
