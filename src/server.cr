require "./authority"
require "./db/migrate"
require "./cli/command_line"

exit Authority::CommandLine.run(ARGV) unless ARGV.empty?

Authority::PublicAddress.warn_about_proxy
Authority.migrate!
Authority.prepare
Authority.start Authority.handlers
