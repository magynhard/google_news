# frozen_string_literal: true

require 'bundler/setup'
require 'google_news'
require 'google_news/cli'
require 'stringio'
require 'date'
require 'time'

FIXTURES_DIR = File.expand_path('fixtures', __dir__)

def fixture_path(name)
  File.join(FIXTURES_DIR, name)
end

def read_fixture(name)
  File.read(fixture_path(name))
end

def stub_rss_request(body, capture: nil)
  allow(URI).to receive(:parse).and_call_original
  allow_any_instance_of(URI::HTTPS).to receive(:open) do |uri, options|
    capture << { url: uri.to_s, options: options } if capture
    StringIO.new(body)
  end
end

RSpec.configure do |config|
  config.example_status_persistence_file_path = '.rspec_status'
  config.filter_run_excluding live: true unless ENV['LIVE_TESTS'] == '1'

  config.expect_with :rspec do |c|
    c.syntax = :expect
  end
end
