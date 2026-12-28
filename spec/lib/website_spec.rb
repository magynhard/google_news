# frozen_string_literal: true

require 'spec_helper'

RSpec.describe GoogleNews, '.website' do
  let(:headlines_xml) { read_fixture('headlines.xml') }

  it 'normalizes URLs and uses canonical locale parameters without legacy 3ahl/-419 bugs' do
    captured = []
    stub_rss_request(headlines_xml, capture: captured)

    GoogleNews.website('https://www.starlink.com/', n: 1)
    GoogleNews.website('https://www.bbc.com/news/', country: 'gb', language: 'en', n: 1)
    GoogleNews.website('heise.de', 'security', country: 'de', language: 'de', when_period: '7d', n: 1)

    expect(captured[0][:url]).to eq('https://news.google.com/rss/search?q=site%3Awww.starlink.com&hl=en-US&gl=US&ceid=US%3Aen')
    expect(captured[1][:url]).to eq('https://news.google.com/rss/search?q=site%3Awww.bbc.com%2Fnews&hl=en-GB&gl=GB&ceid=GB%3Aen')
    expect(captured[2][:url]).to eq('https://news.google.com/rss/search?q=site%3Aheise.de+security+when%3A7d&hl=de-DE&gl=DE&ceid=DE%3Ade')

    captured.each do |request|
      expect(request[:url]).not_to include('3ahl=')
      expect(request[:url]).not_to include('-419')
    end
  end

  it 'raises ArgumentError for blank sites or sites containing whitespace' do
    expect { GoogleNews.website('') }.to raise_error(ArgumentError, /site/)
    expect { GoogleNews.website('https:///') }.to raise_error(ArgumentError, /site/)
    expect { GoogleNews.website('bbc.com news') }.to raise_error(ArgumentError, /whitespace/)
  end

  it 'fetches live website articles from Google News', live: true do
    items = GoogleNews.website('bbc.com', country: 'gb', language: 'en', n: 5)
    expect(items.length).to eq(5)
    items.each do |item|
      expect(item[:link]).to match(%r{\Ahttps?://})
      expect(item[:descriptions]).to be_an(Array)
    end
  end
end
