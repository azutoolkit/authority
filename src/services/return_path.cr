module Authority
  # Where a person goes once they have signed in. Only a path on this server: anything else would let a link to the
  # sign-in page end on somebody else's site.
  module ReturnPath
    HOME     = "/"
    MAX_SIZE = 2000

    def self.safe(text : String?) : String
      return HOME if text.nil? || text.size > MAX_SIZE || !text.starts_with?('/')
      # Browsers read // and /\ as the start of a host, and drop tabs and line ends
      return HOME if text.size > 1 && text[1].in?('/', '\\')
      return HOME if text.matches?(/[\s\\\p{C}]/)
      text
    end

    # *path* with the way back added, unless that is home.
    def self.append(path : String, back : String?) : String
      back = safe(back)
      return path if back == HOME
      "#{path}#{path.includes?('?') ? '&' : '?'}#{URI::Params.encode({"return_to" => back})}"
    end
  end
end
