# frozen_string_literal: true

source 'https://rubygems.org'

gem 'apexcharts'
gem 'aws-sdk-s3'
gem 'bootsnap', require: false
gem 'caxlsx', '~> 4.0'
gem 'chartkick'
gem 'cocoon'
gem 'cssbundling-rails'
gem 'devise'
gem 'devise-security'
gem 'enum_help'
gem 'erb', '~> 4.0'
gem 'faraday'
gem 'friendly_id'
gem 'geocoder'
gem 'groupdate'
gem 'i18n'
gem 'i18n-tasks', require: false
# Image Processing 2.x no longer installs its processor adapters automatically.
gem 'image_processing', '~> 2.0', '>= 2.0.3'
gem 'jbuilder'
gem 'jsbundling-rails'
# json 3.x breaks rack-session 2.1.2 (JSON.parse arity); 2.21.2 includes the
# fix for the JSON generator heap buffer overflow advisory (CVE-2026-54696)
gem 'json', '~> 2.21'
gem 'kamal', require: false
gem 'kredis'
gem 'mini_magick', '~> 5.3', require: false
gem 'money'
gem 'name_of_person'
# Keep the transitive SSH client above the patched 7.3.6 security baseline.
gem 'net-ssh', '~> 7.3', '>= 7.3.6', require: false
gem 'noticed'
gem 'paper_trail'
gem 'paranoia'
gem 'pg', '~> 1.1'
gem 'phonelib', '~> 0.10'
gem 'propshaft'
gem 'puma', '>= 5.0'
gem 'pundit'
# Security baseline for Rack 3.2.
gem 'rack', '~> 3.2.9', require: false
gem 'rack-attack'
gem 'rails', '~> 8.1.4', '>= 8.1.4.1'
gem 'rails-i18n'
gem 'redis'
gem 'roo'
gem 'roo-xls'
# Active Storage uses the system libvips shared library to analyze images.
gem 'ruby-vips', '~> 2.3', require: false
gem 'secure_headers'
gem 'sidekiq'
gem 'solid_cable'
gem 'solid_cache'
gem 'solid_queue'
gem 'stimulus-rails'
gem 'thruster', require: false
gem 'turbo-rails'
gem 'tzinfo-data'
gem 'valid_email2', '~> 7.0'
gem 'view_component'
# Keep the Action Cable WebSocket driver above the patched baseline.
gem 'websocket-driver', '>= 0.9.2', '< 1', require: false
gem 'wicked'
gem 'wicked_pdf'

group :development do
  gem 'awesome_print'
  gem 'better_errors'
  gem 'binding_of_caller'
  gem 'foreman'
  gem 'letter_opener_web'
  gem 'overcommit'
  gem 'pry-rails'
  gem 'web-console'
end

group :development, :test do
  gem 'brakeman', require: false
  gem 'bundler-audit', require: false
  gem 'debug', require: 'debug/prelude'
  gem 'dotenv-rails'
  gem 'factory_bot_rails'
  gem 'faker'
  gem 'rspec-rails'
  gem 'rubocop', require: false
  gem 'rubocop-performance', require: false
  gem 'rubocop-rails', require: false
end

group :test do
  gem 'capybara'
  gem 'database_cleaner-active_record'
  gem 'selenium-webdriver'
  gem 'shoulda-matchers'
  gem 'simplecov', require: false
  gem 'timecop'
  gem 'webdrivers'
end

group :production, :staging do
  gem 'lograge'
end

group :development, :production, :staging do
  gem 'mission_control-jobs'
end
