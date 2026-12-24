module Authority
  struct SecondFactors::NewPage
    include BrowserPage

    def initialize(@email : String, @return_to : String)
    end

    def render_html : String
      view data: {"email" => @email, "return_to" => @return_to}
    end
  end
end
