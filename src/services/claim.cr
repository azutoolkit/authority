module Authority
  # Decides which of several callers gets something that can be had once: a code, a link, a device's answer.
  module Claim
    # Runs one UPDATE and says whether it changed the row. *update* must name in its conditions what it takes away, so
    # that the second caller, which PostgreSQL makes wait for the first, finds nothing left. A model's `update_all` does
    # not do: it reads the keys first, and every caller would then change the row.
    def self.won?(update : CQL::Update) : Bool
      update.commit.rows_affected == 1
    end
  end
end
