# A Stint is addressed by its number within its Race (PATCH /races/:token/stints/:number).
class NumberStintsUniquely < ActiveRecord::Migration[8.1]
  def change
    change_column_null :stints, :number, false
    add_index :stints, %i[race_id number], unique: true
  end
end
