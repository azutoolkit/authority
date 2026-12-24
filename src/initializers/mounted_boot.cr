# Before it starts, Azu checks whether the routes' access rules can work, and up to 1.24.0 it judges the routes of a
# mounted app by the rules of the app it is mounted in. The pages here have none, so the site with its API would not
# start. Only that check reads this table: without the mounts it judges each app by its own rules, and `src/server.cr`
# asks it for the API too. Delete this file, and that line, with the Azu release that checks mounted apps itself.
class Azu::Router
  def route_table(include_mounts : Bool = true) : Array(RouteEntry)
    previous_def(false)
  end
end
