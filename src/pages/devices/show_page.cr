module Authority
  # Asks whether a device may act for the person.
  struct Devices::ShowPage
    include BrowserPage

    def initialize(@email : String, @client : Client, @scopes : Hash(String, String), @user_code : String)
    end

    def render_html : String
      view data: {"email" => @email, "application" => @client.name, "homepage" => @client.homepage_uri,
                  "scopes" => @scopes.values, "user_code" => @user_code}
    end
  end
end
