class AddPasswordToRaces < ActiveRecord::Migration[8.1]
  def change
    add_column :races, :password, :string
  end
end
