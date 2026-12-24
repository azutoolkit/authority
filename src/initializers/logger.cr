Log.setup_from_env(
  default_level: Azu::CONFIG.env.test? ? Log::Severity::None : Log::Severity::Info,
  backend: Log::IOBackend.new(formatter: Azu::LogFormat),
)
