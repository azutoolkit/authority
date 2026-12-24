module Authority
  struct PasswordResets::NewPage
    include BrowserPage

    def initialize(@email : String)
    end

    def render_html : String
      view data: {"email" => @email}
    end
  end
end
