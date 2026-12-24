require "./authority"
require "./db/migrate"
require "./cli/command_line"

exit Authority::CommandLine.run(ARGV) unless ARGV.empty?

Authority::Settings.check_environment
Authority::PublicAddress.warn_about_proxy
Authority.migrate!
Authority::OAuth::Configuration.apply
handlers = Authority.handlers
Authority::API.app.validate_pipeline!(handlers) # see src/initializers/mounted_boot.cr
Authority.start handlers
