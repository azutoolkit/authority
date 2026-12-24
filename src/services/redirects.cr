module Authority
  # Which addresses a sign-in may send a browser back to. A code sent to the wrong one is a stolen account, so an
  # address must match exactly; only the port of an app on the person's own machine may differ (RFC 8252).
  module Redirects
    LOOPBACK = {"localhost", "127.0.0.1", "::1", "[::1]"}
    MAX_SIZE = 2000

    # What is wrong with registering *text*, or nil. *confidential* clients run on a server, so they get no custom scheme.
    def self.problem(text : String, confidential : Bool) : String?
      return "is longer than #{MAX_SIZE} characters" if text.size > MAX_SIZE
      return "must not contain spaces or control characters" if text.matches?(/[\s\p{C}]/)
      uri = URI.parse(text)
      scheme = uri.scheme.presence
      return "must be a full address with a scheme" if scheme.nil?
      return "must not have a fragment (#)" if uri.fragment
      return "must not name a user" if uri.user
      return "must not contain a wildcard" if text.includes?('*')

      case scheme
      when "https" then "must name a host" if uri.host.presence.nil?
      when "http"  then "must be https; http is for localhost" unless loopback?(uri)
      else
        private_scheme_problem(scheme, confidential)
      end
    rescue URI::Error
      "is not an address"
    end

    # Whether *asked* is one of *registered*.
    def self.match?(registered : Array(String), asked : String) : Bool
      return true if registered.includes?(asked)
      wanted = without_port(asked) || return false
      registered.any? { |address| without_port(address) == wanted }
    end

    # Sends the browser to *address*, which is encoded already: `HTTP::Server::Response#redirect` would encode it again.
    def self.send(context : HTTP::Server::Context, address : String, status : HTTP::Status = :found) : Nil
      context.response.status = status
      context.response.headers["Location"] = address
    end

    # *address* with *params* added to its query. Empty ones are left out.
    def self.with_params(address : String, params : Hash(String, String)) : String
      uri = URI.parse(address)
      added = URI::Params.build { |form| params.each { |name, value| form.add(name, value) unless value.empty? } }
      uri.query = [uri.query.presence, added.presence].compact.join('&').presence
      uri.to_s
    end

    # An address on the person's own machine without its port, nil for any other address. A native app listens on
    # whatever port is free.
    private def self.without_port(text : String) : String?
      uri = URI.parse(text)
      return unless uri.scheme == "http" && loopback?(uri) && uri.user.nil? && uri.fragment.nil?
      uri.port = nil
      uri.to_s
    rescue URI::Error
      nil
    end

    private def self.loopback?(uri : URI) : Bool
      LOOPBACK.includes?(uri.host)
    end

    # A scheme of an app must hold a dot (com.example.app): that keeps out javascript:, data: and the like, and makes a
    # clash with another app unlikely.
    private def self.private_scheme_problem(scheme : String, confidential : Bool) : String?
      return "must be https" if confidential
      "must be https, or a scheme of your own such as com.example.app:" unless scheme.matches?(/\A[a-z][a-z0-9+-]*(\.[a-z0-9+-]+)+\z/i)
    end
  end
end
