# frozen_string_literal: true

require 'spec_helper'
require 'json'
require 'open3'

RSpec.describe GoogleNews::CLI do
  let(:headlines_xml) { read_fixture('headlines.xml') }
  let(:empty_xml) { read_fixture('empty_feed.xml') }
  let(:stdout) { StringIO.new }
  let(:stderr) { StringIO.new }

  it 'outputs valid JSON without banner or raw_item and with ISO-8601 pub_date' do
    stub_rss_request(headlines_xml)

    exit_code = described_class.run(['-n', '2'], stdout: stdout, stderr: stderr)

    expect(exit_code).to eq(0)
    expect(stderr.string).to eq('')

    parsed = JSON.parse(stdout.string)
    expect(parsed.length).to eq(2)
    expect(parsed.first.keys).to contain_exactly('title', 'link', 'pub_date', 'source', 'source_url', 'guid', 'descriptions')
    expect(parsed.first).not_to have_key('raw_item')
    expect(parsed.first['pub_date']).to eq('2026-12-28T12:00:00Z')
    expect(parsed.first['source']).to eq('Example News')
    expect(parsed.first['descriptions']).to be_an(Array)
  end

  it 'supports pretty JSON and text output formats' do
    stub_rss_request(headlines_xml)

    pretty_code = described_class.run(['-n', '1', '--format', 'pretty'], stdout: stdout, stderr: stderr)
    expect(pretty_code).to eq(0)
    expect(stdout.string).to include("\n  {\n")
    expect(JSON.parse(stdout.string).length).to eq(1)

    text_out = StringIO.new
    text_code = described_class.run(['-n', '1', '-f', 'text'], stdout: text_out, stderr: stderr)
    expect(text_code).to eq(0)
    expect(text_out.string).to include('1. Ruby 4.0 Released With Major Performance Gains - Example News')
    expect(text_out.string).to include('Example News | 2026-12-28T12:00:00Z')
    expect(text_out.string).to include('https://news.google.com/rss/articles/item-1')
  end

  it 'prints a friendly message for empty text output' do
    stub_rss_request(empty_xml)

    exit_code = described_class.run(['-f', 'text'], stdout: stdout, stderr: stderr)
    expect(exit_code).to eq(0)
    expect(stdout.string.strip).to eq('No news articles found.')
  end

  it 'routes topic, geo, search, and website+keyword flags with date filters' do
    captured = []
    stub_rss_request(headlines_xml, capture: captured)

    expect(described_class.run(['--topic', 'SCIENCE', '-c', 'de', '-l', 'de', '-n', '1'], stdout: StringIO.new, stderr: stderr)).to eq(0)
    expect(described_class.run(['--geo', 'New York', '--n', '1'], stdout: StringIO.new, stderr: stderr)).to eq(0)
    expect(described_class.run(['--keyword', 'Ruby', '--when', '7d', '--after', '2026-12-01', '--before', '2026-12-28', '-n', '1'], stdout: StringIO.new, stderr: stderr)).to eq(0)
    expect(described_class.run(['--website', 'https://bbc.com/news/', '--search', 'climate', '--when', '2d', '-n', '1'], stdout: StringIO.new, stderr: stderr)).to eq(0)

    expect(captured[0][:url]).to eq('https://news.google.com/rss/headlines/section/topic/SCIENCE?hl=de-DE&gl=DE&ceid=DE%3Ade')
    expect(captured[1][:url]).to eq('https://news.google.com/rss/headlines/section/geo/New%20York?hl=en-US&gl=US&ceid=US%3Aen')
    expect(captured[2][:url]).to eq('https://news.google.com/rss/search?q=Ruby+when%3A7d+after%3A2026-12-01+before%3A2026-12-28&hl=en-US&gl=US&ceid=US%3Aen')
    expect(captured[3][:url]).to eq('https://news.google.com/rss/search?q=site%3Abbc.com%2Fnews+climate+when%3A2d&hl=en-US&gl=US&ceid=US%3Aen')
  end

  it 'returns exit code 1 and writes diagnostics to stderr on invalid arguments or fetch errors' do
    expect(described_class.run(['--unknown-flag'], stdout: stdout, stderr: stderr)).to eq(1)
    expect(stderr.string).to include('Error:')

    err2 = StringIO.new
    expect(described_class.run(['--format', 'xml'], stdout: stdout, stderr: err2)).to eq(1)
    expect(err2.string).to include('Invalid format')

    err3 = StringIO.new
    expect(described_class.run(['--topic', 'SPORTS', '--geo', 'Berlin'], stdout: stdout, stderr: err3)).to eq(1)
    expect(err3.string).to include('mutually exclusive')

    err4 = StringIO.new
    expect(described_class.run(['--when', '7d'], stdout: stdout, stderr: err4)).to eq(1)
    expect(err4.string).to include('require --keyword/--search or --website/--source')

    err5 = StringIO.new
    expect(described_class.run(['unexpected-arg'], stdout: stdout, stderr: err5)).to eq(1)
    expect(err5.string).to include('Unexpected arguments')

    err6 = StringIO.new
    expect(described_class.run(['--topic', 'INVALID'], stdout: stdout, stderr: err6)).to eq(1)
    expect(err6.string).to include('Invalid topic name')

    allow_any_instance_of(URI::HTTPS).to receive(:open).and_raise(SocketError.new('offline'))
    err7 = StringIO.new
    expect(described_class.run(['-n', '1'], stdout: stdout, stderr: err7)).to eq(1)
    expect(err7.string).to include('Failed to fetch')
  end

  it 'runs the bin/google_news executable for --version and --help' do
    bin_path = File.expand_path('../../bin/google_news', __dir__)

    version_out, version_err, version_status = Open3.capture3('ruby', bin_path, '--version')
    expect(version_status.exitstatus).to eq(0)
    expect(version_err).not_to include('Error:')
    expect(version_out.strip).to eq("google_news #{GoogleNews::VERSION}")

    help_out, help_err, help_status = Open3.capture3('ruby', bin_path, '--help')
    expect(help_status.exitstatus).to eq(0)
    expect(help_err).not_to include('Error:')
    expect(help_out).to include('Usage: google_news [options]')
    expect(help_out).to include('--website, --source SITE')
    expect(help_out).to include('--when PERIOD')
  end
end
