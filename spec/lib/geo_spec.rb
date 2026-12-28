# frozen_string_literal: true

require 'spec_helper'

RSpec.describe GoogleNews, '.geo' do
  let(:headlines_xml) { read_fixture('headlines.xml') }

  it 'encodes spaces as %20 and non-ASCII characters properly in path segments' do
    captured = []
    stub_rss_request(headlines_xml, capture: captured)

    GoogleNews.geo('Berlin', country: 'de', language: 'de', n: 1)
    GoogleNews.geo('New York', n: 1)
    GoogleNews.geo('München', country: 'de', language: 'de', n: 1)

    expect(captured[0][:url]).to eq('https://news.google.com/rss/headlines/section/geo/Berlin?hl=de-DE&gl=DE&ceid=DE%3Ade')
    expect(captured[1][:url]).to eq('https://news.google.com/rss/headlines/section/geo/New%20York?hl=en-US&gl=US&ceid=US%3Aen')
    expect(captured[2][:url]).to eq('https://news.google.com/rss/headlines/section/geo/M%C3%BCnchen?hl=de-DE&gl=DE&ceid=DE%3Ade')
  end

  it 'raises ArgumentError for blank or nil positions' do
    expect { GoogleNews.geo('') }.to raise_error(ArgumentError, /position/)
    expect { GoogleNews.geo('   ') }.to raise_error(ArgumentError, /position/)
    expect { GoogleNews.geo(nil) }.to raise_error(ArgumentError, /position/)
  end

  it 'fetches live geo headlines for Berlin from Google News', live: true do
    items = GoogleNews.geo('Berlin', country: 'de', language: 'de', n: 5)
    expect(items.length).to eq(5)
    items.each do |item|
      expect(item[:link]).to match(%r{\Ahttps?://})
      expect(item[:descriptions]).to be_an(Array)
    end
  end
end
