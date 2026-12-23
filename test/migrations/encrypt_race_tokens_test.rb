require "test_helper"
require Rails.root.join("db/migrate/20261223120000_encrypt_race_tokens")

class EncryptRaceTokensTest < ActiveSupport::TestCase
  def stored_tokens = Race.connection.select_values("SELECT token FROM races ORDER BY id")
  def migrate(direction) = ActiveRecord::Migration.suppress_messages { EncryptRaceTokens.new.public_send(direction) }

  test "plain tokens are encrypted and still find their Races; rolling back restores them" do
    plain = Race.order(:id).map(&:token)
    Race.find_each { Race.where(id: it.id).update_all([ "token = ?", it.token ]) }
    assert_equal plain, stored_tokens

    migrate :up
    assert_empty stored_tokens & plain
    assert_equal races(:one), Race.find_by(token: "racelinkoneracelinkone01")

    migrate :down
    assert_equal plain, stored_tokens
  end
end
