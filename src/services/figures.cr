module Authority
  # What the console shows first: how many there are of everything, and how signing in goes.
  class Figures
    DAYS = 14

    record Day, date : Time, signed_in : Int64, refused : Int64

    getter users : Int64 { User.query.count.to_i64 }
    getter disabled_users : Int64 { User.where.not(disabled_at: nil).count.to_i64 }
    getter two_factor_users : Int64 { Authenticator.where.not(confirmed_at: nil).count.to_i64 }
    getter clients : Int64 { Client.query.count.to_i64 }
    getter consents : Int64 { Consent.where(revoked_at: nil).count.to_i64 }

    getter locked_users : Int64 do
      now = @now
      User.where { locked_until > now }.count.to_i64
    end

    getter sessions : Int64 do
      Sessions.live(@now).count.to_i64
    end

    getter recent : Array(AuditEvent) do
      AuditEvent.where { (action != "session.sign_in") | (outcome != "ok") }.order_by(id: :desc).limit(10).all
    end

    # One entry for each of the last `DAYS` days, those without a sign-in too.
    getter sign_ins : Array(Day) do
      first = @now.to_utc.at_beginning_of_day - (DAYS - 1).days
      counts = count_sign_ins(first)
      Array.new(DAYS) do |index|
        date = first + index.days
        Day.new(date, counts[{date.to_s("%F"), "ok"}]? || 0_i64, counts[{date.to_s("%F"), "refused"}]? || 0_i64)
      end
    end

    def initialize(@now : Time = Azu::Clock.now)
    end

    # The database counts: there may be many.
    private def count_sign_ins(since : Time) : Hash({String, String}, Int64)
      rows = AuthorityDB.exec_query do |connection|
        connection.query_all(<<-SQL, since, as: {String, String, Int64})
          SELECT to_char(created_at, 'YYYY-MM-DD'), outcome, count(*) FROM audit_events
          WHERE action = 'session.sign_in' AND created_at >= $1 GROUP BY 1, 2
          SQL
      end
      rows.to_h { |day, outcome, count| { {day, outcome}, count } }
    end
  end
end
