module Authority
  class User
    include CQL::ActiveRecord::Model(String)
    db_context AuthorityDB, :users

    EMAIL = /\A[^@\s<>"]+@[^@\s<>".]+(\.[^@\s<>".]+)+\z/

    property email : String
    property name : String
    @[JSON::Field(ignore: true)]
    property password_digest : String?
    property role : String = ::Authority::Role::User.name
    property picture : String?
    property email_verified_at : Time?
    property disabled_at : Time?
    property failed_sign_ins : Int32 = 0
    property locked_until : Time?
    property password_changed_at : Time?
    property last_signed_in_at : Time?
    # Tokens issued before this moment are no longer honoured
    property tokens_valid_from : Time?
    property created_at : Time?
    property updated_at : Time?

    normalizes :email, with: ->(value : String) { User.normalize_email(value) }
    normalizes :name, with: ->(value : String) { value.strip }

    def initialize(@email : String, @name : String)
    end

    def self.normalize_email(value : String) : String
      value.strip.downcase
    end

    def self.with_email(email : String) : User?
      find_by(email: normalize_email(email))
    end

    def role_level : Role
      Role.from_name?(role) || Role::User
    end

    def enabled? : Bool
      disabled_at.nil?
    end

    def email_verified? : Bool
      !email_verified_at.nil?
    end

    def locked?(now : Time = Azu::Clock.now) : Bool
      locked_until.try { |time| time > now } || false
    end
  end
end
