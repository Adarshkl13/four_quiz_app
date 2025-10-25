set :output, "log/cron.log"
env :PATH, ENV["PATH"]

every 1.day, at: "5:00 am" do
  rake "questions:generate_bulk"
end

if ENABLE_HINDI_QUIZ
  every 1.day, at: "5:30 am" do
    rake "questions:generate_hindi"
  end
end
