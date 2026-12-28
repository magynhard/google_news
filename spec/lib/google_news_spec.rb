# frozen_string_literal: true

require 'spec_helper'
require 'net/http'
require 'openssl'
require 'rss'
require 'socket'

RSpec.describe GoogleNews do
  let(:headlines_xml) { read_fixture('headlines.xml') }
  let(:empty_xml) { read_fixture('empty_feed.xml') }
  let(:invalid_html) { read_fixture('invalid.html') }

  it 'has version 0.2.0' do
    expect(GoogleNews::VERSION).to eq('0.2.0')
  end

  it 'exposes only the documented public singleton methods' do
    expect(GoogleNews.singleton_methods(false)).to contain_exactly(:headlines, :topic, :geo, :search, :website)
  end

  describe 'item parsing' do
    it 'parses ol clusters, single entries, empty descriptions, plain text, source metadata, and guid' do
      stub_rss_request(headlines_xml)
      items = GoogleNews.headlines(n: 10)

      expect(items.length).to eq(4)

      first = items[0]
      expect(first[:title]).to eq('Ruby 4.0 Released With Major Performance Gains - Example News')
      expect(first[:link]).to eq('https://news.google.com/rss/articles/item-1')
      expect(first[:pub_date]).to be_a(Time)
      expect(first[:source]).to eq('Example News')
      expect(first[:source_url]).to eq('https://www.example-news.test')
      expect(first[:guid]).to eq('guid-item-1')
      expect(first[:raw_item]).to be_a(RSS::Rss::Channel::Item)
      expect(first[:descriptions]).to eq([
        {
          title: 'Ruby 4.0 & JIT Update',
          link: 'https://news.google.com/rss/articles/item-1a',
          author: 'Example News'
        },
        {
          title: 'Benchmarks look strong',
          link: 'https://news.google.com/rss/articles/item-1b',
          author: 'Tech Daily'
        }
      ])

      expect(items[1][:descriptions]).to eq([
        {
          title: 'Single Description Story',
          link: 'https://news.google.com/rss/articles/item-2',
          author: 'World Wire'
        }
      ])

      expect(items[2][:descriptions]).to eq([])
      expect(items[3][:descriptions]).to eq([])
    end

    it 'returns an empty array for a valid empty RSS feed' do
      stub_rss_request(empty_xml)
      expect(GoogleNews.headlines(n: 5)).to eq([])
    end

    it 'normalizes nil descriptions to an empty array' do
      item = Struct.new(:title, :link, :pubDate, :description, :source, :guid).new(
        'No desc',
        'https://example.test/no-desc',
        Time.utc(2026, 12, 28),
        nil,
        nil,
        nil
      )
      fake_feed = Struct.new(:items).new([item])
      stub_rss_request(headlines_xml)
      allow(RSS::Parser).to receive(:parse).and_return(fake_feed)

      results = GoogleNews.headlines(n: 1)
      expect(results.first[:descriptions]).to eq([])
      expect(results.first[:source]).to be_nil
      expect(results.first[:source_url]).to be_nil
      expect(results.first[:guid]).to be_nil
    end
  end

  describe 'limit handling (n:)' do
    it 'does not perform an HTTP request when n <= 0' do
      expect_any_instance_of(URI::HTTPS).not_to receive(:open)
      expect(GoogleNews.headlines(n: 0)).to eq([])
      expect(GoogleNews.headlines(n: -5)).to eq([])
    end

    it 'returns all items when n is nil or larger than the feed' do
      stub_rss_request(headlines_xml)
      expect(GoogleNews.headlines(n: nil).length).to eq(4)
      expect(GoogleNews.headlines(n: 50).length).to eq(4)
    end

    it 'truncates items to n when n is smaller than the feed' do
      stub_rss_request(headlines_xml)
      expect(GoogleNews.headlines(n: 2).length).to eq(2)
    end
  end

  describe 'request options' do
    it 'forwards open_timeout, read_timeout, and user_agent to URI#open' do
      captured = []
      stub_rss_request(headlines_xml, capture: captured)

      GoogleNews.headlines(n: 1, open_timeout: 2, read_timeout: 4, user_agent: 'CustomAgent/1.0')

      expect(captured.first[:options]).to eq(
        'User-Agent' => 'CustomAgent/1.0',
        open_timeout: 2,
        read_timeout: 4
      )
    end
  end

  describe 'error handling' do
    shared_examples 'handles fetch error' do |error_instance|
      it "wraps #{error_instance.class} in GoogleNews::FetchError when raise_on_error: true" do
        allow_any_instance_of(URI::HTTPS).to receive(:open).and_raise(error_instance)

        expect { GoogleNews.headlines(n: 5) }.to raise_error(GoogleNews::FetchError) do |err|
          expect(err).to be_a(GoogleNews::Error)
          expect(err.url).to start_with('https://news.google.com/rss?')
          expect(err.original_error).to eq(error_instance)
        end
      end

      it "warns in English and returns [] for #{error_instance.class} when raise_on_error: false" do
        allow_any_instance_of(URI::HTTPS).to receive(:open).and_raise(error_instance)

        expect do
          expect(GoogleNews.headlines(n: 5, raise_on_error: false)).to eq([])
        end.to output(/\[GoogleNews\] Failed to fetch /).to_stderr
      end
    end

    include_examples 'handles fetch error', OpenURI::HTTPError.new('503 Service Unavailable', StringIO.new)
    include_examples 'handles fetch error', Net::OpenTimeout.new('open timed out')
    include_examples 'handles fetch error', Net::ReadTimeout.new('read timed out')
    include_examples 'handles fetch error', SocketError.new('dns failure')
    include_examples 'handles fetch error', Errno::ECONNREFUSED.new('connection refused')
    include_examples 'handles fetch error', OpenSSL::SSL::SSLError.new('ssl handshake failed')

    it 'raises GoogleNews::FetchError on non-RSS HTML responses' do
      stub_rss_request(invalid_html)

      expect { GoogleNews.headlines(n: 5) }.to raise_error(GoogleNews::FetchError, /Invalid or empty RSS feed/) do |err|
        expect(err.url).to start_with('https://news.google.com/rss?')
        expect(err.original_error).to be_nil
      end
    end

    it 'returns [] and warns on non-RSS HTML responses when raise_on_error: false' do
      stub_rss_request(invalid_html)

      expect do
        expect(GoogleNews.headlines(n: 5, raise_on_error: false)).to eq([])
      end.to output(/\[GoogleNews\] Invalid or empty RSS feed/).to_stderr
    end
  end
end
