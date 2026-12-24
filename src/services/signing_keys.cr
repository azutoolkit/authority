require "openssl_ext"

module Authority
  # The RSA keys tokens are signed with. A new key is published before it signs, so that an application which keeps a
  # copy of the published keys knows it by then; an old one stays published while a token signed with it may still be used.
  module SigningKeys
    BITS = 2048
    # How long a new key is published before it signs
    PUBLISHED_FIRST = 15.minutes
    CACHE_FOR       = 30.seconds
    # An advisory lock of PostgreSQL ("auth" in ASCII): two servers starting together make one key
    LOCK = 0x61757468_i64

    # What Authly signs and verifies with now.
    record Ring, id : String, private_pem : String, public_pems : Hash(String, String)

    @@ring : Ring?
    @@read_at : Time::Instant?

    def self.ring : Ring
      known, read_at = @@ring, @@read_at
      return known if known && read_at && Azu::Clock.instant - read_at < CACHE_FOR
      @@read_at = Azu::Clock.instant
      @@ring = load
    end

    def self.forget : Nil
      @@ring = nil
    end

    # Adds a key. It signs after `PUBLISHED_FIRST`. With *now*, for a key that leaked: it signs at once and every token
    # signed before stops working, because the old keys are deleted.
    def self.rotate(actor : Actor, now : Bool = false) : SigningKey
      raise Forbidden.new("Only a super admin rotates the signing keys") unless actor.role.super_admin?
      Audit.critical("signing_key.rotate", actor, Audit::Target.new("signing_key", nil), {immediately: now}) do |event|
        key = SigningKey.transaction do
          SigningKey.query.delete_all if now
          generate(now ? Azu::Clock.now : Azu::Clock.now + PUBLISHED_FIRST)
        end || raise CQL::Error.new("the signing key could not be saved")
        event.update_columns(target_id: key.id)
        forget
        key
      end
    end

    # Deletes the keys no usable token can be signed with any more.
    def self.prune : Nil
      keys = in_order
      expired = keys - published(keys)
      expired.each(&.delete!)
      forget unless expired.empty?
    end

    private def self.load : Ring
      keys = in_order
      keys = first_key if keys.empty?
      signer = signer(keys)
      Ring.new(signer.id!, SecretBox.open(signer.sealed_private_pem, "signing_key"),
        published(keys).to_h { |key| {key.id!, key.public_pem} })
    end

    private def self.first_key : Array(SigningKey)
      SigningKey.transaction do
        AuthorityDB.exec("SELECT pg_advisory_xact_lock(#{LOCK})")
        generate(Azu::Clock.now) if in_order.empty?
      end
      in_order
    end

    private def self.in_order : Array(SigningKey)
      SigningKey.query.order_by(signs_from: :asc, id: :asc).all
    end

    # The newest key whose time has come.
    private def self.signer(keys : Array(SigningKey)) : SigningKey
      now = Azu::Clock.now
      keys.reverse.find { |key| key.signs_from <= now } || keys.first
    end

    # A key is published until every token signed before the next key took over has expired.
    private def self.published(keys : Array(SigningKey)) : Array(SigningKey)
      still_used = Azu::Clock.now - Settings.refresh_lifetime - Settings.access_lifetime
      keys.each_with_index.reject do |(_, index)|
        keys[index + 1]?.try { |successor| successor.signs_from < still_used } || false
      end.map(&.first).to_a
    end

    private def self.generate(signs_from : Time) : SigningKey
      pair = OpenSSL::PKey::RSA.new(BITS)
      key = SigningKey.new(pair.public_key.to_pem, SecretBox.seal(pair.to_pem, "signing_key"), signs_from)
      key.save!
      key
    end
  end
end
