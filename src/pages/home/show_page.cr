module Authority
  struct Home::ShowPage
    include BrowserPage

    def initialize(@user : User, @providers : Array(Hash(String, String)))
    end

    def render_html : String
      view data: {"name" => @user.name, "email" => @user.email, "verified" => @user.email_verified?, "providers" => @providers,
                  "console" => @user.role_level.console?}
    end
  end
end
