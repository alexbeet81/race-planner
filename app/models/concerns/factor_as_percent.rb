# Factors are stored as multipliers (0.99, 1.006) but edited as "% slower": 1.006 → 0.6, 0.99 → -1.
module FactorAsPercent
  extend ActiveSupport::Concern

  class_methods do
    def factor_as_percent(factor, as:)
      define_method(as) do
        value = self[factor]
        value && ((value.to_d - 1) * 100).round(3).to_s("F").delete_suffix(".0")
      end

      define_method(:"#{as}=") do |percent|
        self[factor] = percent.blank? ? nil : 1 + percent.to_s.to_d / 100
      end
    end
  end
end
