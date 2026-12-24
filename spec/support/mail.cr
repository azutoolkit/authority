# The mail the worker would send now.
module Mailbox
  # Runs what waits in the queue and returns the newest mail.
  def self.newest : Azu::Mail::Message
    all.last? || raise "no mail was sent"
  end

  def self.all : Array(Azu::Mail::Message)
    queue = JoobQ::Keys.queue("mail")
    while job = Authority.redis.run("mail") { |redis| redis.lpop(queue) }.as(String?)
      Azu::Mail::DeliveryJob.from_json(job).perform
    end
    Azu::Mail.deliveries
  end

  # The path of the link in *message*.
  def self.link(message : Azu::Mail::Message = newest) : String
    message.text.not_nil!.match!(/http\S+/)[0].lchop(Authority::PublicAddress.to_s)
  end
end
