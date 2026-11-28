class Position < ApplicationRecord
  after_create_commit :broadcast_fix

  validates :latitude, presence: true, numericality: { greater_than_or_equal_to: -90, less_than_or_equal_to: 90 }
  validates :longitude, presence: true, numericality: { greater_than_or_equal_to: -180, less_than_or_equal_to: 180 }

  private

  def broadcast_fix
    return unless HawkerProfile.instance.broadcasting?

    broadcast_replace_to "hawker_profile", target: "hawker-fix", partial: "home/fix", locals: { position: self }
    broadcast_replace_to "hawker_profile", target: "map-waiting", partial: "home/map_body", locals: { position: self }
    Stop.on_route.each(&:broadcast_stop_card)
  end
end
