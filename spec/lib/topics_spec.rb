# frozen_string_literal: true

require 'spec_helper'

RSpec.describe GoogleNews, '.topic' do
  let(:headlines_xml) { read_fixture('headlines.xml') }

  it 'supports every constant in GoogleNews::TOPICS' do
    captured = []
    stub_rss_request(headlines_xml, capture: captured)

    GoogleNews::TOPICS.each do |topic|
      GoogleNews.topic(topic, n: 1)
    end

    GoogleNews::TOPICS.each_with_index do |topic, index|
      expect(captured[index][:url]).to eq("https://news.google.com/rss/headlines/section/topic/#{topic}?hl=en-US&gl=US&ceid=US%3Aen")
    end
  end

  it 'normalizes lowercase symbols and surrounding whitespace' do
    captured = []
    stub_rss_request(headlines_xml, capture: captured)

    GoogleNews.topic('  sports ', country: 'de', language: 'de', n: 1)
    GoogleNews.topic(:technology, n: 1)

    expect(captured[0][:url]).to eq('https://news.google.com/rss/headlines/section/topic/SPORTS?hl=de-DE&gl=DE&ceid=DE%3Ade')
    expect(captured[1][:url]).to eq('https://news.google.com/rss/headlines/section/topic/TECHNOLOGY?hl=en-US&gl=US&ceid=US%3Aen')
  end

  it 'raises GoogleNews::InvalidTopicError for unsupported topics' do
    expect { GoogleNews.topic('CRYPTO') }.to raise_error(GoogleNews::InvalidTopicError) do |err|
      expect(err).to be_a(GoogleNews::Error)
      expect(err.message).to include('CRYPTO')
    end
  end

  it 'fetches live SPORTS headlines from Google News', live: true do
    items = GoogleNews.topic('SPORTS', n: 5)
    expect(items.length).to eq(5)
    items.each do |item|
      expect(item[:link]).to match(%r{\Ahttps?://})
      expect(item[:descriptions]).to be_an(Array)
    end
  end
end
