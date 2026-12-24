module Authority::OAuth
  # Answers what Authly asks about people.
  class OwnerDirectory
    include Authly::AuthorizableOwner

    # Applications never see a password: there is no password grant.
    def authorized?(username : String, password : String) : Bool
      false
    end

    # The claims of an ID token. Who the person is and nothing more: name and email are read from /oauth/userinfo,
    # which knows the scopes that were allowed.
    def id_token(user_id : String) : Hash(String, String | Int64)
      user = User.find_by(id: user_id, disabled_at: nil) || raise Authly::Error(400).new(:invalid_grant)
      now = Time.utc
      {
        "sub" => user.id!,
        "iss" => Authly.config.issuer,
        "iat" => now.to_unix,
        "exp" => (now + Authly.config.access_ttl).to_unix,
      } of String => String | Int64
    end

    # Social sign-in is `SocialSignIn`'s, never by a matching email.
    def resolve_social_owner(profile : Authly::SocialProfile) : String?
      nil
    end

    def self.userinfo(user_id : String) : Hash(String, JSON::Any)
      user = User.find_by(id: user_id, disabled_at: nil) || raise Authly::Error(401).new(:invalid_token)
      claims = {
        "name"           => JSON::Any.new(user.name),
        "email"          => JSON::Any.new(user.email),
        "email_verified" => JSON::Any.new(user.email_verified?),
      }
      user.picture.try { |picture| claims["picture"] = JSON::Any.new(picture) }
      user.updated_at.try { |time| claims["updated_at"] = JSON::Any.new(time.to_unix) }
      claims
    end
  end
end
