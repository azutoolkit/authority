module Authority
  struct Registrations::NewPage
    include BrowserPage

    def initialize(@name : String, @email : String, @return_to : String)
    end

    def render_html : String
      view data: {"name" => @name, "email" => @email, "return_to" => @return_to, "password_min_length" => Settings.password_min_length,
                  "sign_in_path" => ReturnPath.append("/sign-in", @return_to)}
    end
  end
end
