# Gemfile
source "https://rubygems.org"

gem "rails", "~> 7.2.2", ">= 7.2.2.2"
ruby "3.1.2"
gem "sprockets-rails"
gem "pg", "~> 1.1"
gem "puma", ">= 5.0"
gem "importmap-rails"
gem "turbo-rails"
gem "stimulus-rails"
gem "jbuilder"
gem "pdf-reader"
gem "certified"
gem "sassc-rails"
gem "bootstrap", "~> 5.3"
gem "devise"
gem "tzinfo-data", platforms: %i[mswin mswin64 mingw x64_mingw jruby]
gem "bootsnap", require: false
gem "nokogiri", "~> 1.16"


group :development, :test do
  gem "debug", platforms: %i[mri mswin mswin64 mingw x64_mingw], require: "debug/prelude"
  gem "dotenv-rails"
  gem "brakeman", require: false
  gem "rubocop-rails-omakase", require: false
  gem "rtesseract", require: false     # keep OCR local only
  gem "whenever",   require: false     # use Heroku Scheduler in prod instead
end

group :development do
  gem "web-console"
  gem "error_highlight", ">= 0.4.0", platforms: [:ruby]
end

group :test do
  gem "capybara"
  gem "selenium-webdriver"
end
