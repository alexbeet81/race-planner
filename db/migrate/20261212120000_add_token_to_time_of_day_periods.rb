class AddTokenToTimeOfDayPeriods < ActiveRecord::Migration[8.0]
  def change
    add_column :time_of_day_periods, :token, :string
    # One-way door: once these tokens are in shared links, rolling back breaks them.
    up_only { execute "UPDATE time_of_day_periods SET token = replace(gen_random_uuid()::text, '-', '')" }
    change_column_null :time_of_day_periods, :token, false
    add_index :time_of_day_periods, :token, unique: true
  end
end
