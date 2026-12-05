class AddTokenToRaces < ActiveRecord::Migration[8.1]
  def change
    add_column :races, :token, :string
    # Backfill existing rows so the column can be NOT NULL; new rows get has_secure_token.
    up_only { execute "UPDATE races SET token = replace(gen_random_uuid()::text, '-', '')" }
    change_column_null :races, :token, false
    add_index :races, :token, unique: true
  end
end
