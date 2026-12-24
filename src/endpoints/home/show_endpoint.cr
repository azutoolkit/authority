module Authority
  struct Home::ShowEndpoint
    include Azu::Endpoint(NoInput, Home::ShowPage)
    include BrowserEndpoint

    get "/"

    def call : Home::ShowPage
      user = signed_in!.user
      connected = Identity.where(user_id: user.id!).all.map(&.provider)
      Home::ShowPage.new(user, SocialProviders.buttons.reject { |button| connected.includes?(button["name"]) })
    end
  end
end
