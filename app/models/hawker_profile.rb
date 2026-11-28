class HawkerProfile < ApplicationRecord
  after_update_commit :broadcast_stall, if: -> { saved_change_to_availability? }
  after_update_commit :broadcast_live, if: -> { saved_change_to_broadcasting? }, unless: -> { saved_change_to_availability? }
  after_update_commit :broadcast_screen, if: -> { saved_change_to_availability? || saved_change_to_broadcasting? }
  after_update_commit :prune_positions, if: -> { saved_change_to_availability? && !working? }

  validates :availability, inclusion: { in: %w[online offline] }
  validate :broadcasting_requires_working

  def self.instance
    find_or_create_by!(id: 1)
  end

  def working?
    availability == "online"
  end

  def go_online!
    update!(availability: "online", broadcasting: true)
  end

  def go_offline!
    transaction do
      Stop.requested.find_each(&:void!)
      Stop.on_route.find_each(&:drop!)
      update!(availability: "offline", broadcasting: false)
    end
  end

  def pause!
    update!(broadcasting: false)
  end

  def resume!
    update!(broadcasting: true) if working?
  end

  def last_position
    Position.order(created_at: :desc).first
  end

  private

  def broadcasting_requires_working
    return unless broadcasting?

    errors.add(:broadcasting, "cannot be on while the hawker is offline") unless working?
  end

  def broadcast_stall
    broadcast_replace_to "hawker_profile", target: "stall", partial: "home/stall", locals: { profile: self, last_position: last_position }
  end

  def broadcast_screen
    broadcast_replace_to "hawker_screen", target: "screen", partial: "hawkers/screen", locals: { profile: self }.merge(Stop.workspace_locals)
  end

  def broadcast_live
    broadcast_replace_to "hawker_profile", target: "live", partial: "home/live", locals: { profile: self, last_position: last_position }
  end

  def prune_positions
    PrunePositionsJob.perform_later(Time.current)
  end
end
