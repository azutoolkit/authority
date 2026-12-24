require "cql"

# Lists are read newest first by id, and a page starts at the last id of the page before. CQL up to 1.2.6 makes ids
# that follow the clock to the millisecond and are random within it, so two events of the audit log could change places.
# Here an id made in the same millisecond is the one before it plus one. Delete this file with the CQL release that
# does so itself.
module CQL::ULIDCompat
  @@lock = Mutex.new
  @@latest = 0_u128

  def self.generate : String
    now = Time.utc.to_unix_ms.to_u128 << 80
    id = now | Random::Secure.rand(UInt128) >> 48
    @@lock.synchronize do
      # Also when the clock went back
      id = @@latest + 1 if id >> 80 <= @@latest >> 80
      @@latest = id
    end
    encode(id)
  end

  private def self.encode(id : UInt128) : String
    String.build(26) { |text| 25.downto(0) { |place| text << ENCODING[(id >> (5 * place)) & 31] } }
  end
end
