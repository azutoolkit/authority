module Authority
  # The address people and applications reach this server at (AUTHORITY_URL): the issuer of its tokens and the start of
  # every link it sends.
  module PublicAddress
    LOOPBACK = {"localhost", "127.0.0.1", "[::1]"}

    class_getter uri : URI { parse(configured) }

    def self.to_s : String
      uri.to_s
    end

    def self.https? : Bool
      uri.scheme == "https"
    end

    # The address of *path* on this server.
    def self.join(path : String) : String
      "#{uri}#{path}"
    end

    # AUTHORITY_URL, or this machine outside production: a token must not name an issuer that nobody can reach.
    def self.configured(strict : Bool = Azu.strict_environment?) : String
      ENV["AUTHORITY_URL"]?.presence || begin
        raise ArgumentError.new("AUTHORITY_URL is not set: the address people reach this server at") if strict
        "http://localhost:#{Azu::CONFIG.port}"
      end
    end

    # An https address means that a proxy stands in front, unless this process has the certificate itself.
    def self.warn_about_proxy : Nil
      return if !https? || Azu::CONFIG.tls? || !Azu::CONFIG.trusted_proxies.empty?
      Log.for("authority").warn { "TRUSTED_PROXIES is not set: behind a proxy every visitor counts as one address, for the limits and in the audit log" }
    end

    # Raises `ArgumentError` unless *text* can be an issuer: https, or http on this machine, and nothing after the host.
    def self.parse(text : String) : URI
      uri = URI.parse(text.rstrip('/'))
      host = uri.host.presence
      problem =
        if host.nil? || uri.scheme.nil?
          "must be an address such as https://auth.example.com"
        elsif uri.scheme != "https" && !(uri.scheme == "http" && LOOPBACK.includes?(host))
          "must start with https:// (http:// is accepted for localhost)"
        elsif !uri.path.empty? || uri.query || uri.fragment || uri.user
          "must not have a path, a query or a user"
        end
      raise ArgumentError.new("AUTHORITY_URL #{problem}") if problem
      uri
    end
  end
end
