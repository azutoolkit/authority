# Stands in for GitHub: answers with the profile a spec wants. There is no way to reach the real one here.
class FakeProvider
  include Authly::Social::HttpClient

  property id = 4242
  property email = "ada@example.com"
  property? verified = true

  def post_form(url : String, params : Hash(String, String), headers : HTTP::Headers = HTTP::Headers.new) : Authly::Social::HttpResponse
    answer({access_token: "token", token_type: "bearer", scope: "read:user user:email"})
  end

  def get(url : String, headers : HTTP::Headers = HTTP::Headers.new) : Authly::Social::HttpResponse
    return answer([{email: email, primary: true, verified: verified?, visibility: nil}]) if url.ends_with?("/emails")
    answer({id: id, login: "ada", name: "Ada", email: email, avatar_url: nil})
  end

  private def answer(body) : Authly::Social::HttpResponse
    Authly::Social::HttpResponse.new(200, body.to_json, HTTP::Headers.new)
  end

  # Registers GitHub with this in its place, for the block.
  def self.use(&)
    fake = new
    before = Authly.config.social_http_client
    Authly.config.social_http_client = fake
    Authority::IdentityProvider.new("github", "client", Authority::SocialProviders.seal("github", "secret")).save!
    yield fake
  ensure
    before.try { |client| Authly.config.social_http_client = client }
  end
end

class Browser
  # Goes through the sign-in with GitHub from the form on *path*. Returns the answer to GitHub's redirect back.
  def with_github(path : String = "/sign-in")
    start = submit(path, {"provider" => "github"}, "/sign-in/with")
    away = get(start.location.not_nil!).location.not_nil!
    get("/oauth/social/github/callback?#{URI::Params.encode({"code" => "x", "state" => URI.parse(away).query_params["state"]})}")
  end
end
