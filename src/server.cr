require "./authority"
require "./db/migrate"
require "./cli/command_line"

exit Authority::CommandLine.run(ARGV) unless ARGV.empty?

Authority::Settings.check_environment
Authority.migrate!
Authority::OAuth::Configuration.apply
Authority.start Authority.handlers
