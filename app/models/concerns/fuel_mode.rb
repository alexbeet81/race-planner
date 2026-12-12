# How hard a Stint is driven for fuel, shared by Stints and Reference Laps (GLOSSARY: Fuel Mode).
module FuelMode
  extend ActiveSupport::Concern

  MODES = %w[standard fuel_save].freeze

  included do
    enum :fuel_mode, MODES.index_by(&:itself), validate: true
  end

  # i18n-tasks-use t("fuel_modes.standard")
  # i18n-tasks-use t("fuel_modes.fuel_save")
  def self.label(mode) = I18n.t("fuel_modes.#{mode}")
end
