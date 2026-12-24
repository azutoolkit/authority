require "../spec_helper"

describe "CQL::ULIDCompat" do
  it "makes ids that sort in the order they were made, also within one millisecond" do
    ids = Array.new(5_000) { CQL::ULIDCompat.generate }
    ids.should eq ids.sort
    ids.uniq.size.should eq 5_000
    ids.all?(/\A[0-7][0-9A-HJKMNP-TV-Z]{25}\z/).should be_true
  end
end
