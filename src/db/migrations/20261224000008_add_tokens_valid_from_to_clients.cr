# An application that was disabled does not get its old tokens back when it is enabled again.
class AddTokensValidFromToClients < CQL::Migration(20261224000008_i64)
  def change
    add_column :clients, :tokens_valid_from, Time, null: true
  end
end
