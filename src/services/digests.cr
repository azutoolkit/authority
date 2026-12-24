require "digest/sha256"

module Authority
  # Random tokens and how they are kept. They hold 256 random bits, so a plain SHA-256 is enough: nobody can guess one,
  # and a copy of the database opens nothing.
  module Digests
    def self.token(prefix : String = "") : String
      prefix + Random::Secure.urlsafe_base64(32)
    end

    def self.of(token : String) : String
      Digest::SHA256.hexdigest(token)
    end

    def self.matches?(digest : String?, token : String) : Bool
      Crypto::Subtle.constant_time_compare(digest || of(""), of(token)) && !digest.nil?
    end
  end
end
