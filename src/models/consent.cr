module Authority
  # What a person allowed an application. Tokens issued before `granted_at` or after `revoked_at` are not honoured.
  class Consent
    include CQL::ActiveRecord::Model(String)
    db_context AuthorityDB, :consents

    property user_id : String
    property client_id : String
    property scopes : String
    property granted_at : Time
    property revoked_at : Time?
    property created_at : Time?
    property updated_at : Time?

    def initialize(@user_id : String, @client_id : String, @scopes : String, @granted_at : Time)
    end

    def scope_list : Array(String)
      WordList.parse(scopes)
    end
  end
end
