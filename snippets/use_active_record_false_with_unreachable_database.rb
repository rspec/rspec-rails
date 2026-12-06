if __FILE__ =~ /^snippets/
  fail "Snippets are supposed to be run from their own directory to avoid side " \
       "effects as e.g. the root `Gemfile`, or `spec/spec_helpers.rb` to be " \
       "loaded by the root `.rspec`."
end

require 'rubygems'

require "bundler/inline"

gemfile(false) do
  source "https://rubygems.org"

  git_source(:github) { |repo| "https://github.com/#{repo}.git" }

  Dir.chdir('..') do
    eval_gemfile 'Gemfile-rspec-dependencies'
    eval_gemfile 'Gemfile-rails-dependencies'
  end

  gem "rspec-rails", path: "../"
end

require "rspec/autorun"

require "active_record/railtie"
require "rspec/rails"

ActiveRecord::Base.establish_connection(adapter: "sqlite3", database: "/nonexistent/database.sqlite3")

RSpec.configure do |config|
  config.use_active_record = false
end

class Foo
end

RSpec.describe Foo do
  it 'does not connect to the database' do
    Foo
  end
end
