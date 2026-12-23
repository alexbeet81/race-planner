# Encrypts the existing Race tokens in place, so Share Links keep working (#160).
class EncryptRaceTokens < ActiveRecord::Migration[8.1]
  class Race < ActiveRecord::Base
    encrypts :token, deterministic: true
  end

  def up
    select_rows("SELECT id, token FROM races").each { |id, token| Race.where(id:).update_all(token:) }
  end

  def down
    Race.pluck(:id, :token).each { |id, token| Race.where(id:).update_all([ "token = ?", token ]) }
  end
end
