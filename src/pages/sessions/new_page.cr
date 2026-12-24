module Authority
  struct Sessions::NewPage
    include BrowserPage

    def initialize(@email : String, @return_to : String, @providers : Array(Hash(String, String)), @sign_up : Bool)
    end

    def render_html : String
      view data: {"email" => @email, "return_to" => @return_to, "providers" => @providers, "sign_up" => @sign_up,
                  "sign_up_path" => ReturnPath.append("/sign-up", @return_to)}
    end
  end
end
