module Authority
  # Where a person types the code a device shows. Following the link of a QR code only fills the code in, so that
  # nobody allows a device by opening a link they were sent.
  struct Devices::NewEndpoint
    include Azu::Endpoint(Devices::NewRequest, Devices::NewPage)
    include BrowserEndpoint

    get "/device"

    def call : Devices::NewPage
      signed_in!
      Devices::NewPage.new(new_request.user_code[0, 20])
    end
  end
end
