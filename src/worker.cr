require "./authority"

# The worker process: sends the mail and deletes what has expired. `authority worker` runs the same.
Authority.work
