# You can change these via environment variables, or they’ll default to 1 and 5.
DAILY_QUIZ_LIFETIME_LIMIT = ENV.fetch("DAILY_QUIZ_LIFETIME_LIMIT", 1).to_i
QP_LIFETIME_LIMIT         = ENV.fetch("QP_LIFETIME_LIMIT", 5).to_i

ENV['ENABLE_HINDI_QUIZ'] ||= "true"
ENABLE_HINDI_QUIZ = ActiveModel::Type::Boolean.new.cast(ENV['ENABLE_HINDI_QUIZ'])

