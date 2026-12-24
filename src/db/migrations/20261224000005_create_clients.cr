# The applications people sign in to, and the scopes they may ask for. Lists (URIs, grant types, scopes) are kept as
# one space-separated text: none of their values can hold a space. Of a secret only the SHA-256 is kept.
class CreateClients < CQL::Migration(20261224000005_i64)
  def change
    create_table :clients do
      primary :id, String, auto_increment: false
      text :name
      text :description, null: true
      text :homepage_uri, null: true
      text :logo_uri, null: true
      boolean :confidential
      text :secret_digest, null: true
      text :previous_secret_digest, null: true
      timestamp :previous_secret_expires_at, null: true
      timestamp :secret_changed_at, null: true
      text :redirect_uris
      text :post_logout_redirect_uris
      text :grant_types
      text :scopes
      text :created_by, null: true
      timestamp :disabled_at, null: true
      timestamps
      index [:name]
      check "confidential = (secret_digest IS NOT NULL)", name: "clients_secret_when_confidential"
    end

    create_table :scopes do
      primary :id, String, auto_increment: false
      text :name
      text :description
      timestamps
      index [:name], unique: true
    end
  end
end
