# Releases a disconnected tab's edit lock, unless the tab used it again after `disconnected_at` (e.g. it reloaded).
class ReleaseEditLockJob < ApplicationJob
  def perform(race, holder, disconnected_at) = EditLock.release(race, holder, unused_since: disconnected_at)
end
