require "./authority"
require "./db/migrate"
require "./cli/command_line"

exit Authority::CommandLine.run(ARGV) unless ARGV.empty?

Authority::PublicAddress.warn_about_proxy
Authority.migrate!
Authority.prepare
handlers = Authority.handlers
Azu::CONFIG.handlers = handlers # Azu up to 1.25.1 checks the API against these before it looks at the ones it is given
Authority.start handlers
