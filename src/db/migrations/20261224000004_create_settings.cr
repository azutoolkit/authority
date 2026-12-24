# Settings an administrator changed from their default. A name set in the environment wins over its row.
class CreateSettings < CQL::Migration(20261224000004_i64)
  def change
    create_table :settings do
      primary :id, String, auto_increment: false
      text :name
      text :value
      text :updated_by, null: true
      timestamps
      index [:name], unique: true
    end
  end
end
