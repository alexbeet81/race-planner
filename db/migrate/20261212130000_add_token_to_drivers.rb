class AddTokenToDrivers < ActiveRecord::Migration[8.0]
  def change
    add_column :drivers, :token, :string
    # One-way door: once these tokens are in shared links, rolling back breaks them.
    up_only { execute "UPDATE drivers SET token = replace(gen_random_uuid()::text, '-', '')" }
    change_column_null :drivers, :token, false
    add_index :drivers, :token, unique: true
  end
end
