class Stop < ApplicationRecord
  class Unavailable < StandardError; end
  class InvalidTransition < StandardError; end

  STATUSES = %w[requested accepted arrived fulfilled declined expired voided dropped].freeze
  ON_ROUTE = %w[accepted arrived].freeze

  belongs_to :customer, strict_loading: true

  validates :address, presence: true
  validates :status, inclusion: { in: STATUSES }
  validates :latitude, numericality: { greater_than_or_equal_to: -90, less_than_or_equal_to: 90 }, allow_nil: true
  validates :longitude, numericality: { greater_than_or_equal_to: -180, less_than_or_equal_to: 180 }, allow_nil: true
  validate :location_paired

  scope :requested, -> { where(status: "requested") }
  scope :on_route, -> { where(status: ON_ROUTE).order(:sequence) }

  after_commit :broadcast_workspace, if: -> { previously_new_record? || saved_change_to_status? }

  def self.workspace_locals
    { requests: requested.includes(:customer).order(:created_at), route: on_route.includes(:customer) }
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
      self.sequence = (Stop.on_route.maximum(:sequence) || 0) + 1
      self.accepted_at = Time.current
      save!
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
    update!(status: "fulfilled")
  end

  def void!
    ensure_status!("requested")
    update!(status: "voided")
  end

  def drop!
    ensure_status!(*ON_ROUTE)
    update!(status: "dropped", sequence: nil)
  end

  private

  def location_paired
    return if latitude.nil? == longitude.nil?

    errors.add(:base, "a stop needs both coordinates or neither")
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
