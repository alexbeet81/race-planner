class DriverDetails < ActiveRecord::Migration[8.1]
  def change
    add_column :drivers, :time_zone, :string, null: false, default: "Europe/London"
    # Existing rows get amber; new ones are given a palette colour by the model.
    add_column :drivers, :colour, :string, null: false, default: "#f59e0b"
    change_column_default :drivers, :colour, from: "#f59e0b", to: nil
    add_column :drivers, :max_stints_in_a_row, :integer
  end
end
