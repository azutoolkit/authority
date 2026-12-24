module Authority
  struct SignOuts::NewPage
    include BrowserPage

    def initialize(@email : String, @client : Client?, @address : String?, @state : String)
    end

    def render_html : String
      view data: {"email" => @email, "application" => @client.try(&.name), "client_id" => @client.try(&.id),
                  "address" => @address, "state" => @state}
    end
  end
end
