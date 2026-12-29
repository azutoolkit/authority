require "../spec_helper"

describe Authority::Record do
  {% for model in Authority::Record.includers %}
    it "finds the table of {{ model }} from its name" do
      {{ model }}.schema.should be(AuthorityDB)
      AuthorityDB.tables.has_key?({{ model }}.table).should be_true
      {{ model }}.count.should be >= 0
    end
  {% end %}
end
