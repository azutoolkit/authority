require "base64"
require "digest/sha256"

module Authority
  # The console under `/ui/`: the static files `frontend/` is built to, in `public/ui`. It draws every page in the
  # browser, so each address below `/ui/` gets the same document, and what that one may load is in its own policy.
  class Console
    include HTTP::Handler

    PREFIX = "/ui"
    # A file here is named after its content: a browser that has one never asks for it again
    ASSETS = "#{PREFIX}/_nuxt/"
    CACHED = "public, max-age=31536000, immutable"

    # Not the ones from a file, and not data, which is never run
    # The style that reka-ui's SelectViewport writes into the page to hide the scrollbar of a list of choices
    LIST_STYLE    = "'sha256-60LHlRjW/B3CtzIoE/Lf1/NEDvko9efWMFaGVhHu/cs='"
    INLINE_SCRIPT = /<script(?![^>]*\b(?:src=|application\/json))[^>]*>(.*?)<\/script>/m

    # The document, with the policy that fits the scripts in it.
    record Document, html : String, policy : String, built_at : Time

    @document : Document?

    def initialize(directory : String = "public")
      @file = File.join(directory, PREFIX, "200.html")
      @assets = Azu::Handler::Static.new(directory, cache_control: CACHED)
    end

    def next=(handler : HTTP::Handler | HTTP::Handler::HandlerProc?)
      @assets.next = handler
      @next = handler
    end

    def call(context : HTTP::Server::Context)
      path = context.request.path
      return call_next(context) unless path == PREFIX || path.starts_with?("#{PREFIX}/")
      return @assets.call(context) if path.starts_with?(ASSETS)
      shell = document
      return call_next(context) unless shell && context.request.method.in?("GET", "HEAD")
      answer(context, shell)
    end

    private def answer(context : HTTP::Server::Context, shell : Document) : Nil
      headers = context.response.headers
      headers["Content-Type"] = "text/html; charset=utf-8"
      headers["Content-Security-Policy"] = shell.policy
      # A new build is used from the next visit on
      headers["Cache-Control"] = "no-cache"
      context.response.content_length = shell.html.bytesize
      context.response.print shell.html unless context.request.method == "HEAD"
    end

    # Read again when the console was built again. Nil when it was not built at all.
    private def document : Document?
      built_at = File.info?(@file).try(&.modification_time)
      return unless built_at
      known = @document
      return known if known && known.built_at == built_at
      html = File.read(@file)
      @document = Document.new(html, policy(html), built_at)
    end

    # No script but the files of this server and the few that the build wrote into the document, by their hashes.
    private def policy(html : String) : String
      scripts = html.scan(INLINE_SCRIPT).map { |match| "'sha256-#{Base64.strict_encode(Digest::SHA256.digest(match[1]))}'" }
      CONTENT_SECURITY_POLICY.sub("script-src 'self'", "script-src 'self' #{scripts.uniq!.join(' ')}")
        .sub("style-src 'self'", "style-src 'self' #{LIST_STYLE}")
    end
  end
end
