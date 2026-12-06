class ApplicationRecord < ActiveRecord::Base
  primary_abstract_class

  # Live updates (ADR 0002): saving a Race or any record that has a `race` tells every open page of that Race
  # to refresh (morph).
  after_commit { try(:race)&.refresh_open_pages }
end
