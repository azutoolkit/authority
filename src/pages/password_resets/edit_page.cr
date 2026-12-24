module Authority
  struct PasswordResets::EditPage
    include BrowserPage

    def initialize(@email : String, @token : String)
    end

    def render_html : String
      view data: {"email" => @email, "token" => @token, "password_min_length" => Settings.password_min_length}
    end
  end
end
