require "azu/verify"

# What `azu verify` accepts, and why. Requiring this does no work in the server.
Azu::Verify.exempt("access.admin_mfa", "* /api/v1/*",
  because: "the operator decides with the setting two_factor_console, and the API's enrolment gate then asks it on every route")
