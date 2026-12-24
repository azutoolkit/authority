require "./authority"
require "./db/migrate"
require "./cli/command_line"

exit Authority::CommandLine.run(ARGV) unless ARGV.empty?

Authority::Settings.check_environment
Authority::PublicAddress.warn_about_proxy
Authority.migrate!
Authority::OAuth::Configuration.apply
Authority.start Authority.handlers
