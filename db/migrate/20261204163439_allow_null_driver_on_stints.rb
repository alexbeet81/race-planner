class AllowNullDriverOnStints < ActiveRecord::Migration[8.1]
  def change
    change_column_null :stints, :driver_id, true
  end
end
