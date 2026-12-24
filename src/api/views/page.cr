module Authority::API
  # One page of a list, newest first. `next_cursor` is what to ask for to get the page after it, nil on the last one.
  struct Page(T)
    include JSON::Serializable

    getter items : Array(T)
    @[JSON::Field(emit_null: true)]
    getter next_cursor : String?

    def initialize(@items : Array(T), @next_cursor : String? = nil)
    end
  end

  # A short list, given whole.
  struct Items(T)
    include JSON::Serializable

    getter items : Array(T)

    def initialize(@items : Array(T))
    end
  end

  # An account or an application named in another record.
  struct Reference
    include JSON::Serializable

    getter id : String
    getter name : String

    def initialize(@id : String, @name : String)
    end

    # The accounts named by *ids*, by id.
    def self.users(ids : Array(String)) : Hash(String, Reference)
      return {} of String => Reference if ids.empty?
      User.where(id: ids.uniq).all.to_h { |user| {user.id!, new(user.id!, user.email)} }
    end

    def self.clients(ids : Array(String)) : Hash(String, Reference)
      return {} of String => Reference if ids.empty?
      Client.where(id: ids.uniq).all.to_h { |client| {client.id!, new(client.id!, client.name)} }
    end
  end
end
