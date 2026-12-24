require "openssl/cipher"
require "openssl/hmac"

module Authority
  # Encrypts what must be read back (signing keys, authenticator secrets, provider secrets) with AUTHORITY_SECRETS_KEY.
  # Each value is bound to its *purpose*, so one copied to another row or column cannot be opened there.
  module SecretBox
    CIPHER    = "aes-256-gcm"
    VERSION   = "v1."
    IV_BYTES  = 12
    TAG_BYTES = 16

    class Unreadable < Exception
      def initialize
        super("A stored secret cannot be read: AUTHORITY_SECRETS_KEY is not the key it was sealed with")
      end
    end

    def self.seal(text : String, purpose : String) : String
      iv = Random::Secure.random_bytes(IV_BYTES)
      cipher = OpenSSL::Cipher.new(CIPHER)
      cipher.encrypt
      cipher.key = key(purpose)
      cipher.iv = iv
      sealed = IO::Memory.new
      sealed.write(cipher.update(text))
      sealed.write(cipher.final)
      VERSION + Base64.strict_encode(iv + cipher.gcm_tag + sealed.to_slice)
    end

    def self.open(sealed : String, purpose : String) : String
      raise Unreadable.new unless encoded = sealed.lchop?(VERSION)
      bytes = Base64.decode(encoded)
      raise Unreadable.new if bytes.size < IV_BYTES + TAG_BYTES

      cipher = OpenSSL::Cipher.new(CIPHER)
      cipher.decrypt
      cipher.key = key(purpose)
      cipher.iv = bytes[0, IV_BYTES]
      cipher.gcm_tag = bytes[IV_BYTES, TAG_BYTES]
      text = IO::Memory.new
      text.write(cipher.update(bytes[(IV_BYTES + TAG_BYTES)..]))
      text.write(cipher.final)
      text.to_s
    rescue Base64::Error | OpenSSL::Cipher::Error
      raise Unreadable.new
    end

    # A key of its own for each purpose. The secret is random already, so one HMAC is enough to derive it.
    private def self.key(purpose : String) : Bytes
      OpenSSL::HMAC.digest(:sha256, Azu::Env.secret("AUTHORITY_SECRETS_KEY"), "authority:#{purpose}")
    end
  end
end
