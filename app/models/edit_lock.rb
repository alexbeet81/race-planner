# The edit lock on a Race's Availability Lanes (ADR 0003): at most one per Race, held by a browser tab's presence id
# for one edit. Taking it is one insert that does nothing on conflict, so the first one wins. A lock idle for
# STALE_AFTER is cleared by the next take. Takes and releases are broadcast on the Race's presence stream.
class EditLock < ApplicationRecord
  STALE_AFTER = 10.seconds

  belongs_to :race

  scope :stale, -> { where(active_at: ..STALE_AFTER.ago) }
  scope :fresh, -> { where.not(active_at: ..STALE_AFTER.ago) }

  # True when `holder` now holds the lock (newly or again).
  def self.take(race, holder)
    return false if holder.blank?

    stale.where(race:).each { release(race, it.holder) }
    taken = insert_all([ { race_id: race.id, holder:, active_at: Time.current } ], unique_by: :race_id).any?
    PresenceChannel.broadcast(race, locked: holder) if taken
    taken || keep(race, holder)
  end

  # True when `holder` holds the lock; it counts as activity.
  def self.keep(race, holder) = holder.present? && where(race:, holder:).update_all(active_at: Time.current).positive?

  # Whether a tab other than `holder` holds a live lock, so `holder`'s edit must be refused.
  def self.held_by_other?(race, holder) = fresh.where(race:).where.not(holder: holder.to_s).exists?

  # `unused_since`: only if the lock hasn't been active since then (a tab that disconnected, then reloaded and used it).
  def self.release(race, holder, unused_since: nil)
    locks = where(race:, holder:)
    locks = locks.where(active_at: ..unused_since) if unused_since
    PresenceChannel.broadcast(race, unlocked: holder) if locks.delete_all.positive?
  end
end
