# Log cron output here
set :output, "log/cron.log"
env :PATH, ENV["PATH"]    # ensure your PATH is available to cron

# Run your existing bulk generator every day at 5:00 AM (server local time)
every 1.day, at: "5:00 am" do
  rake "questions:generate_bulk"
end
