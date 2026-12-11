# The edit lock on a Race's Availability Lanes (EditLock). The holder is the tab's X-Presence-Id.
# 409 means another tab holds it; nothing else answers 409.
class EditLocksController < ApplicationController
  before_action { @race = Race.find_by!(token: params[:race_id]) }

  def create = head(EditLock.take(@race, presence_id) ? :no_content : :conflict)

  def update = head(EditLock.keep(@race, presence_id) ? :no_content : :conflict)
end
