# frozen_string_literal: true

require 'spec_helper'

RSpec.describe GoogleNews, '.headlines' do
  let(:headlines_xml) { read_fixture('headlines.xml') }

  it 'builds canonical hl=<lang>-<COUNTRY>&gl=<COUNTRY>&ceid=<COUNTRY>:<lang> query parameters' do
    captured = []
    stub_rss_request(headlines_xml, capture: captured)

    items = GoogleNews.headlines(n: 2)
    expect(items.length).to eq(2)
    expect(captured.first[:url]).to eq('https://news.google.com/rss?hl=en-US&gl=US&ceid=US%3Aen')
  end

  it 'handles mismatched country and language codes accurately' do
    captured = []
    stub_rss_request(headlines_xml, capture: captured)

    GoogleNews.headlines(country: 'de', language: 'en', n: 1)
    expect(captured.first[:url]).to eq('https://news.google.com/rss?hl=en-DE&gl=DE&ceid=DE%3Aen')
  end

  it 'raises ArgumentError for blank country or language' do
    expect { GoogleNews.headlines(country: '  ') }.to raise_error(ArgumentError, /country/)
    expect { GoogleNews.headlines(language: '') }.to raise_error(ArgumentError, /language/)
  end

  it 'fetches live headlines from Google News', live: true do
    items = GoogleNews.headlines(n: 5)
    expect(items.length).to eq(5)
    items.each do |item|
      expect(item).to include(:title, :link, :pub_date, :source, :source_url, :guid, :descriptions, :raw_item)
      expect(item[:link]).to match(%r{\Ahttps?://})
      expect(item[:descriptions]).to be_an(Array)
    end
  end
end
