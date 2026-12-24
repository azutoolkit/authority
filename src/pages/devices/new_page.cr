module Authority
  struct Devices::NewPage
    include BrowserPage

    def initialize(@user_code : String)
    end

    def render_html : String
      view data: {"user_code" => @user_code}
    end
  end
end
