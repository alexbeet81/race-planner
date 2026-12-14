class AddStartingGuessToReferenceLaps < ActiveRecord::Migration[8.0]
  def change
    add_column :reference_laps, :starting_guess, :boolean, null: false, default: false
  end
end
