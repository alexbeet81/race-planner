class CreateEditLocks < ActiveRecord::Migration[8.0]
  def change
    create_table :edit_locks do |t|
      t.references :race, null: false, foreign_key: true, index: { unique: true }
      t.string :holder, null: false
      t.datetime :active_at, null: false
    end
  end
end
