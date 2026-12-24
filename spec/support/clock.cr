# Runs the block with a clock that moves only when told to.
def with_fake_clock(&)
  clock = Azu::Clock::Fake.new
  Azu::Clock.use(clock) { yield clock }
end
