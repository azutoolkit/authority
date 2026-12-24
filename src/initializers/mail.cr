require "azu/joobq"
require "azu/mail"
require "azu/mail/joobq"

# Mail is sent by a worker process, so that a slow mail server never keeps a person waiting.
JoobQ.configure do |config|
  config.rest_api_enabled = false
  queue "mail", 2, Azu::Mail::DeliveryJob
end
Azu::Jobs.install
