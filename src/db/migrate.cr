require "./migrations/**"

module Authority
  # Applies the pending migrations and returns their names. CQL takes an advisory lock, so several instances may start
  # at once.
  def self.migrate! : Array(String)
    migrator = CQL::Migrator.new(AuthorityDB, CQL::MigratorConfig.new(auto_sync: false, verbose: false))
    pending = migrator.pending_migrations.map(&.name)
    migrator.up unless pending.empty?
    pending.each { |name| Log.info { "applied migration #{name}" } }
    pending
  end
end
