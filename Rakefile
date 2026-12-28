# frozen_string_literal: true

require 'bundler/gem_tasks'
require 'rspec/core/rake_task'

#
# Run default task to list available rake tasks.
#
task :default do
  system 'rake --tasks'
end

desc 'Start an IRB console with GoogleNews loaded'
task :console do
  require_relative 'lib/google_news'
  require 'irb'
  ARGV.clear
  IRB.start
end

desc 'Build the google_news gem package'
task :build_gem do
  version = GoogleNews::VERSION
  gem_file = "google_news-#{version}.gem"
  File.delete(gem_file) if File.exist?(gem_file)
  sh 'gem', 'build', 'google_news.gemspec'
end

desc 'Build and publish the google_news gem package'
task publish: :build_gem do
  version = GoogleNews::VERSION
  gem_file = "google_news-#{version}.gem"
  if File.exist?(gem_file)
    sh 'gem', 'push', gem_file
  else
    warn 'No gem file found to publish.'
  end
end

namespace :example do
  desc 'Fetch and print sample German headlines'
  task :headlines do
    require_relative 'lib/google_news'
    headlines = GoogleNews.headlines(n: 10, language: 'de', country: 'de')
    headlines.each do |item|
      puts "Title: #{item[:title]}"
      puts "Source: #{item[:source]}"
      puts "Link: #{item[:link]}"
      puts "Published At: #{item[:pub_date]}"
      puts "Descriptions: #{item[:descriptions]}"
      puts '-' * 40
    end
  end
end

RSpec::Core::RakeTask.new(:spec)

desc 'Run the RSpec test suite'
task test: :spec

desc 'Validate RBS type signatures'
task :rbs do
  if defined?(Bundler)
    Bundler.with_unbundled_env { sh 'rbs', '-I', 'sig', 'validate' }
  else
    sh 'rbs', '-I', 'sig', 'validate'
  end
end
