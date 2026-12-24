module Authority
  struct Consents::NewPage
    include BrowserPage

    # *host* is where the person goes next, so that they can see it before they agree
    def initialize(@client : Client, @user : User, @scopes : Hash(String, String), @token : String, @host : String?)
    end

    def render_html : String
      view data: {"application" => @client.name, "description" => @client.description, "homepage" => @client.homepage_uri,
                  "logo" => @client.logo_uri, "email" => @user.email, "scopes" => @scopes.values, "token" => @token,
                  "host" => @host}
    end
  end
end
