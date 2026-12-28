# frozen_string_literal: true

require 'spec_helper'

RSpec.describe GoogleNews, '.search' do
  let(:headlines_xml) { read_fixture('headlines.xml') }

  it 'encodes the search query and builds canonical locale parameters' do
    captured = []
    stub_rss_request(headlines_xml, capture: captured)

    GoogleNews.search('Ruby on Rails', country: 'us', language: 'en', n: 2)
    expect(captured.first[:url]).to eq('https://news.google.com/rss/search?q=Ruby+on+Rails&hl=en-US&gl=US&ceid=US%3Aen')
  end

  it 'appends when_period, after, and before filters using String, Time, and Date values' do
    captured = []
    stub_rss_request(headlines_xml, capture: captured)

    GoogleNews.search(
      'Ruby',
      when_period: '7D',
      after: Date.new(2026, 12, 1),
      before: Time.utc(2026, 12, 28, 15, 30),
      n: 1
    )
    expect(captured.first[:url]).to eq(
      'https://news.google.com/rss/search?q=Ruby+when%3A7d+after%3A2026-12-01+before%3A2026-12-28&hl=en-US&gl=US&ceid=US%3Aen'
    )

    GoogleNews.search('Ruby', after: '2026-12-01', before: '2026-12-20', n: 1)
    expect(captured.last[:url]).to eq(
      'https://news.google.com/rss/search?q=Ruby+after%3A2026-12-01+before%3A2026-12-20&hl=en-US&gl=US&ceid=US%3Aen'
    )
  end

  it 'raises ArgumentError for blank queries or invalid filter values' do
    expect { GoogleNews.search('  ') }.to raise_error(ArgumentError, /query/)
    expect { GoogleNews.search('Ruby', when_period: '7weeks') }.to raise_error(ArgumentError, /when_period/)
    expect { GoogleNews.search('Ruby', after: '2026-13-40') }.to raise_error(ArgumentError, /after/)
    expect { GoogleNews.search('Ruby', before: 'not-a-date') }.to raise_error(ArgumentError, /before/)
  end

  it 'fetches live search results from Google News', live: true do
    items = GoogleNews.search('Ruby', when_period: '7d', n: 5)
    expect(items.length).to eq(5)
    items.each do |item|
      expect(item[:link]).to match(%r{\Ahttps?://})
      expect(item[:descriptions]).to be_an(Array)
    end
  end
end
