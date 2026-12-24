module Authority
  # The other providers people may sign in with, as an administrator set them up.
  module SocialProviders
    NAMES = {
      "google" => "Google", "github" => "GitHub", "microsoft" => "Microsoft", "apple" => "Apple",
      "discord" => "Discord", "linkedin" => "LinkedIn", "facebook" => "Facebook",
    }

    def self.enabled : Array(IdentityProvider)
      IdentityProvider.where(disabled_at: nil).order_by(name: :asc).all.select { |row| NAMES.has_key?(row.name) }
    end

    # Name and label of each, for the sign-in page.
    def self.buttons : Array(Hash(String, String))
      enabled.map { |row| {"name" => row.name, "label" => NAMES[row.name]} }
    end

    # Hands Authly the providers as they are now.
    def self.apply : Nil
      Authly.config.social_providers = enabled.to_h { |row| {row.name, build(row)} }
    end

    def self.callback(name : String) : String
      PublicAddress.join("/oauth/social/#{name}/callback")
    end

    def self.seal(name : String, secret : String) : String
      SecretBox.seal(secret, "identity_provider:#{name}")
    end

    private def self.build(row : IdentityProvider) : Authly::Social::Provider
      id, callback = row.provider_client_id, callback(row.name)
      secret = SecretBox.open(row.sealed_secret, "identity_provider:#{row.name}")
      case row.name
      when "google"    then Authly::Social::Google.new(id, secret, callback)
      when "github"    then Authly::Social::GitHub.new(id, secret, callback)
      when "apple"     then Authly::Social::Apple.new(id, secret, callback)
      when "discord"   then Authly::Social::Discord.new(id, secret, callback)
      when "microsoft" then Authly::Social::Microsoft.new(id, secret, callback, tenant: tenant(row))
      when "linkedin"  then linkedin(id, secret, callback)
      when "facebook"  then facebook(id, secret, callback)
      else                  raise NotFound.new("There is no provider named #{row.name}")
      end
    end

    private def self.tenant(row : IdentityProvider) : String
      row.options.try(&.["tenant"]?).try(&.as_s?).presence || "common"
    end

    # LinkedIn does not repeat the nonce in its ID token, so who the person is comes from its userinfo endpoint.
    private def self.linkedin(id : String, secret : String, callback : String) : Authly::Social::Provider
      Authly::Social::GenericOAuth2.new(name: "linkedin", client_id: id, client_secret: secret, redirect_uri: callback,
        authorize_endpoint: "https://www.linkedin.com/oauth/v2/authorization",
        token_endpoint: "https://www.linkedin.com/oauth/v2/accessToken",
        userinfo_endpoint: "https://api.linkedin.com/v2/userinfo")
    end

    private def self.facebook(id : String, secret : String, callback : String) : Authly::Social::Provider
      Authly::Social::GenericOAuth2.new(name: "facebook", client_id: id, client_secret: secret, redirect_uri: callback,
        authorize_endpoint: "https://www.facebook.com/v21.0/dialog/oauth",
        token_endpoint: "https://graph.facebook.com/v21.0/oauth/access_token",
        userinfo_endpoint: "https://graph.facebook.com/v21.0/me?fields=id,name,email",
        scopes: ["public_profile", "email"], uid_field: "id")
    end
  end
end
