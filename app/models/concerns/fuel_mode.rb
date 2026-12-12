# How hard a Stint is driven for fuel, shared by Stints and Reference Laps (GLOSSARY: Fuel Mode).
module FuelMode
  extend ActiveSupport::Concern

  MODES = %w[standard fuel_save].freeze

  included do
    enum :fuel_mode, MODES.index_by(&:itself), validate: true
  end

  # "standard" / "fuel-save", as the glossary writes them. Keys written out so i18n-tasks sees them.
  def self.label(mode) = mode.to_s == "fuel_save" ? I18n.t("fuel_modes.fuel_save") : I18n.t("fuel_modes.standard")
end
