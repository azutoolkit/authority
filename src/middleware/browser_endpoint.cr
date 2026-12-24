module Authority
  # Raised to send the browser somewhere instead of showing the page it asked for. `Refusals` turns it into a redirect.
  class SentElsewhere < Exception
    getter path : String

    def initialize(@path : String)
      super("redirected")
    end
  end

  # What the endpoints that people use in a browser share.
  module BrowserEndpoint
    private def go_to(path : String) : NoReturn
      raise SentElsewhere.new(path)
    end

    # Who is signed in. Anyone else signs in first and comes back.
    private def signed_in! : Sessions::Current
      back = context.request.method == "GET" ? context.request.resource : nil
      context.signed_in || go_to(ReturnPath.append("/sign-in", back))
    end

    # Runs the block; what it refuses is shown on the page at *path*, with the fields the person filled in.
    private def or_back_to(path : String, fields : Hash(String, String) = {} of String => String, &)
      yield
    rescue error : Refusal
      context.flash["error"] = error.message || "That did not work"
      fields.each { |name, value| context.flash["field_#{name}"] = value[0, 200] }
      go_to(path)
    end

    # A field as it was filled in before the form was refused.
    private def filled_in(name : String) : String
      context.flash["field_#{name}"]? || ""
    end
  end

  # A page people see. The template stands under `public/templates` at the path of the class.
  module BrowserPage
    macro included
      include Azu::Response::Negotiable
      include Azu::Templates::Renderable
    end
  end
end
