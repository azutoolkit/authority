require "../spec_helper"

# What the console and other programs rely on, as files. When a difference is intended, write them again with
#
#   UPDATE_GOLDEN=1 crystal spec spec/golden
#
# and read the difference like any other change. `openapi.json` is the whole document. `routes.json` is what every route
# answers to four callers who send it an empty object: the status, the headers a program reads, an error as it is, and of
# a success only the types, so that times and ids do not make it change.
module Golden
  CALLERS = ["anonymous", "user", "viewer", "admin"]
  HEADERS = %w[Content-Type Cache-Control Allow Retry-After Content-Disposition Location]

  # Keys sorted, so that a difference names the line that changed and nothing else.
  def self.canonical(node : JSON::Any) : JSON::Any
    case raw = node.raw
    when Hash  then JSON::Any.new(raw.keys.sort!.to_h { |key| {key, canonical(raw[key])} })
    when Array then JSON::Any.new(raw.map { |item| canonical(item) })
    else            node
    end
  end

  def self.shape(node : JSON::Any) : JSON::Any
    case raw = node.raw
    when Hash   then JSON::Any.new(raw.transform_values { |value| shape(value) })
    when Array  then JSON::Any.new("array")
    when String then JSON::Any.new("string")
    when Int    then JSON::Any.new("integer")
    when Float  then JSON::Any.new("number")
    when Bool   then JSON::Any.new("boolean")
    else             JSON::Any.new("null")
    end
  end

  def self.describe(response) : JSON::Any
    record = {"status" => JSON::Any.new(response.status_code.to_i64)}
    HEADERS.each do |name|
      value = response.headers[name]? || next
      record[name.downcase] = JSON::Any.new(value.gsub(/\d{8}T\d{6}Z/, "<time>"))
    end
    record["body"] = body_of(response)
    JSON::Any.new(record)
  end

  private def self.body_of(response) : JSON::Any
    return JSON::Any.new("none") if response.body.empty?
    body = JSON.parse(response.body)
    return JSON::Any.new("the document") if body["openapi"]?
    return shape(body) if response.status_code < 400
    error = body["error"].as_h.reject("request_id")
    JSON::Any.new({"error" => JSON::Any.new(error)})
  rescue JSON::ParseException
    JSON::Any.new("text")
  end

  def self.routes : JSON::Any
    document = {} of String => JSON::Any
    CALLERS.each do |caller|
      role = Authority::Role.from_name?(caller)
      entries = Authority::API.app.router.route_info.map { |route| {route["path"], route["method"]} }.uniq!.sort!
      entries.reject! { |_, method| method == "HEAD" } # as GET, without the body
      entries.each do |path, method|
        # A browser for each call: one route must not change what the next one answers
        Authority.redis.run("flush", &.flushdb) # and this many sign-ins would be refused
        browser = role ? Browser.of(role) : Browser.new
        response = browser.api(method, path.gsub(/:\w+/, "x"), method == "GET" ? nil : {} of String => String)
        document["#{caller} #{method} #{path}"] = describe(response)
      end
    end
    JSON::Any.new(document)
  end

  def self.check(name : String, node : JSON::Any) : Nil
    path = File.join(__DIR__, name)
    actual = canonical(node).to_pretty_json + "\n"
    return File.write(path, actual) if ENV["UPDATE_GOLDEN"]?

    expected, found = File.read_lines(path), actual.lines
    changes = (0...{expected.size, found.size}.max).select { |index| expected[index]? != found[index]? }.first(20)
    return if changes.empty?
    lines = changes.map { |index| "line #{index + 1}\n  file: #{expected[index]?}\n  now:  #{found[index]?}" }
    fail "#{name} changed (UPDATE_GOLDEN=1 writes it again, if that is intended):\n#{lines.join('\n')}"
  end
end

describe "the contract of the API" do
  it "is described by the same document" do
    document = JSON.parse(Authority::API.document)
    document["info"].as_h.delete("version") # every release changes it
    Golden.check("openapi.json", document)
  end

  it "answers every route as before, to a stranger, a user, a viewer and an administrator" do
    Golden.check("routes.json", Golden.routes)
  end
end
