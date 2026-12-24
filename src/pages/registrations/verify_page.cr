module Authority
  # Asks to read the mail, or with a token to confirm the address. Confirming takes a click, because mail programs open
  # links by themselves.
  struct Registrations::VerifyPage
    include BrowserPage

    def initialize(@email : String?, @token : String, @return_to : String)
    end

    def render_html : String
      view data: {"email" => @email, "token" => @token, "return_to" => @return_to}
    end
  end
end
