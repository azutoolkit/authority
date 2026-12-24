require "../spec_helper"
require "file_utils"

private SCRIPT = "window.__NUXT__={}"
private SHELL  = <<-HTML
  <!DOCTYPE html><html><head><script type="module" src="/ui/_nuxt/a1.js"></script><script>#{SCRIPT}</script>
  <script type="application/json">{"data":1}</script></head></html>
  HTML

# A console built from three files, and the client that asks for it. Nothing stands after it.
private def console(&)
  directory = File.tempname("console")
  Dir.mkdir_p(File.join(directory, "ui/_nuxt"))
  File.write(File.join(directory, "ui/200.html"), SHELL)
  File.write(File.join(directory, "ui/_nuxt/a1.js"), "run()")
  yield Azu::Testing::Client.new(handlers: [Authority::Console.new(directory)] of HTTP::Handler), directory
ensure
  FileUtils.rm_rf(directory) if directory
end

describe Authority::Console do
  it "answers every address of the console with the document, which is always asked for again" do
    console do |client, _|
      ["/ui", "/ui/", "/ui/users/01ABC", "/ui/audit?q=a.b", "/ui/..%2f..%2fetc/passwd"].each do |path|
        page = client.get(path)
        page.status_code.should eq 200
        page.body.should eq SHELL
        page.headers["Content-Type"].should eq "text/html; charset=utf-8"
        page.headers["Cache-Control"].should eq "no-cache"
      end
      client.request("HEAD", "/ui/").body.should be_empty
    end
  end

  it "allows the scripts the build wrote into the document by their hashes, and no other inline script" do
    console do |client, _|
      policy = client.get("/ui/").headers["Content-Security-Policy"]
      policy.should contain "script-src 'self' 'sha256-#{Base64.strict_encode(Digest::SHA256.digest(SCRIPT))}';"
      policy.should_not contain "unsafe"
      policy.scan("sha256-").size.should eq 2 # the other is a style, see LIST_STYLE
    end
  end

  it "lets a browser keep the files named after their content" do
    console do |client, _|
      script = client.get("/ui/_nuxt/a1.js")
      script.body.should eq "run()"
      script.headers["Cache-Control"].should eq Authority::Console::CACHED
      client.get("/ui/_nuxt/gone.js").status_code.should eq 404
    end
  end

  it "takes a new build without a restart" do
    console do |client, directory|
      client.get("/ui/")
      file = File.join(directory, "ui/200.html")
      File.write(file, "<html>new</html>")
      File.touch(file, Time.utc + 1.minute)
      client.get("/ui/").body.should eq "<html>new</html>"
    end
  end

  it "is not there before it is built, and leaves other paths alone" do
    client = Azu::Testing::Client.new(handlers: [Authority::Console.new("/nowhere")] of HTTP::Handler)
    client.get("/ui/").status_code.should eq 404
    console { |built, _| built.get("/uix").status_code.should eq 404 }
  end
end
