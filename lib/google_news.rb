# frozen_string_literal: true

require 'open-uri'
require 'openssl'
require 'rss'
require 'timeout'
require 'uri'
require 'nokogiri'

require_relative 'google_news/version'
require_relative 'google_news/errors'

# Unofficial Ruby client for fetching and parsing Google News RSS feeds.
module GoogleNews
  # Base URL for top headlines RSS feeds.
  HEADLINES_RSS = 'https://news.google.com/rss'.freeze

  # Base URL for topic headline RSS feeds.
  TOPICS_RSS = 'https://news.google.com/rss/headlines/section/topic/'.freeze

  # Base URL for geographic location RSS feeds.
  GEO_RSS = 'https://news.google.com/rss/headlines/section/geo/'.freeze

  # Base URL for search RSS feeds.
  SEARCH_RSS = 'https://news.google.com/rss/search?q='.freeze

  # Supported topic names for {.topic}.
  TOPICS = %w[WORLD NATION BUSINESS TECHNOLOGY ENTERTAINMENT SPORTS SCIENCE HEALTH].freeze

  # Default TCP/TLS connection timeout in seconds.
  DEFAULT_OPEN_TIMEOUT = 5

  # Default socket read timeout in seconds.
  DEFAULT_READ_TIMEOUT = 10

  # Default HTTP User-Agent header sent with RSS requests.
  DEFAULT_USER_AGENT = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/136.0.0.0 Safari/537.36'.freeze

  # Valid format for the `when_period:` search filter (e.g. `"1h"`, `"7d"`, `"1m"`, `"1y"`).
  WHEN_PERIOD_REGEX = /\A\d+[hdmy]\z/i.freeze

  # Valid ISO-8601 date string format (`YYYY-MM-DD`) for `after:` / `before:` filters.
  DATE_STRING_REGEX = /\A(\d{4})-(\d{2})-(\d{2})\z/.freeze

  # Underlying network, TLS, timeout, URI, and RSS parser errors wrapped into {FetchError}.
  FETCH_ERRORS = [
    OpenURI::HTTPError,
    SocketError,
    IOError,
    Timeout::Error,
    SystemCallError,
    OpenSSL::SSL::SSLError,
    RSS::Error,
    URI::InvalidURIError
  ].freeze

  # Fetch top headlines from Google News.
  #
  # @param country [String] ISO country code (e.g. `"us"`, `"de"`, `"gb"`)
  # @param language [String] ISO language code (e.g. `"en"`, `"de"`, `"fr"`)
  # @param n [Integer, nil] maximum number of articles to return (`nil` returns all; `<= 0` returns `[]`)
  # @param open_timeout [Numeric] connection timeout in seconds
  # @param read_timeout [Numeric] read timeout in seconds
  # @param user_agent [String] HTTP User-Agent header
  # @param raise_on_error [Boolean] raise {FetchError} on failure when `true`, or warn and return `[]` when `false`
  # @return [Array<Hash>] parsed news items containing `:title`, `:link`, `:pub_date`, `:source`, `:source_url`, `:guid`, `:descriptions`, and `:raw_item`
  # @raise [ArgumentError] if `country` or `language` is blank
  # @raise [FetchError] if fetching or parsing fails and `raise_on_error` is `true`
  #
  # @example Fetch top 5 US English headlines
  #   GoogleNews.headlines(n: 5)
  #
  # @example Fetch German headlines for Germany without raising on network errors
  #   GoogleNews.headlines(country: 'de', language: 'de', n: 5, raise_on_error: false)
  def self.headlines(
    country: 'us',
    language: 'en',
    n: 10,
    open_timeout: DEFAULT_OPEN_TIMEOUT,
    read_timeout: DEFAULT_READ_TIMEOUT,
    user_agent: DEFAULT_USER_AGENT,
    raise_on_error: true
  )
    url = "#{HEADLINES_RSS}?#{fill_country_lang_params(country, language)}"
    limited_items(url, n, open_timeout: open_timeout, read_timeout: read_timeout, user_agent: user_agent, raise_on_error: raise_on_error)
  end

  # Fetch top headlines for a specific Google News topic.
  #
  # @param topic_name [String, Symbol] one of {TOPICS} (case-insensitive)
  # @param country [String] ISO country code
  # @param language [String] ISO language code
  # @param n [Integer, nil] maximum number of articles to return (`nil` returns all; `<= 0` returns `[]`)
  # @param open_timeout [Numeric] connection timeout in seconds
  # @param read_timeout [Numeric] read timeout in seconds
  # @param user_agent [String] HTTP User-Agent header
  # @param raise_on_error [Boolean] raise {FetchError} on failure when `true`, or warn and return `[]` when `false`
  # @return [Array<Hash>] parsed news items
  # @raise [InvalidTopicError] if `topic_name` is not included in {TOPICS}
  # @raise [ArgumentError] if `country` or `language` is blank
  # @raise [FetchError] if fetching or parsing fails and `raise_on_error` is `true`
  #
  # @example Fetch technology headlines
  #   GoogleNews.topic(:technology, n: 5)
  #
  # @example Fetch sports headlines in German
  #   GoogleNews.topic('SPORTS', country: 'de', language: 'de', n: 3)
  def self.topic(
    topic_name,
    country: 'us',
    language: 'en',
    n: 10,
    open_timeout: DEFAULT_OPEN_TIMEOUT,
    read_timeout: DEFAULT_READ_TIMEOUT,
    user_agent: DEFAULT_USER_AGENT,
    raise_on_error: true
  )
    normalized_topic = topic_name.to_s.strip.upcase
    unless TOPICS.include?(normalized_topic)
      raise InvalidTopicError, "Invalid topic name #{topic_name.inspect}. Expected one of: #{TOPICS.join(', ')}."
    end

    url = "#{TOPICS_RSS}#{normalized_topic}?#{fill_country_lang_params(country, language)}"
    limited_items(url, n, open_timeout: open_timeout, read_timeout: read_timeout, user_agent: user_agent, raise_on_error: raise_on_error)
  end

  # Fetch top headlines for a specific geographic location name.
  #
  # Note: Google News may not support every location name.
  #
  # @param position [String] location name (e.g. `"Berlin"`, `"New York"`)
  # @param country [String] ISO country code
  # @param language [String] ISO language code
  # @param n [Integer, nil] maximum number of articles to return (`nil` returns all; `<= 0` returns `[]`)
  # @param open_timeout [Numeric] connection timeout in seconds
  # @param read_timeout [Numeric] read timeout in seconds
  # @param user_agent [String] HTTP User-Agent header
  # @param raise_on_error [Boolean] raise {FetchError} on failure when `true`, or warn and return `[]` when `false`
  # @return [Array<Hash>] parsed news items
  # @raise [ArgumentError] if `position`, `country`, or `language` is blank
  # @raise [FetchError] if fetching or parsing fails and `raise_on_error` is `true`
  #
  # @example Fetch local news for Berlin in German
  #   GoogleNews.geo('Berlin', country: 'de', language: 'de', n: 5)
  #
  # @example Fetch local news for New York
  #   GoogleNews.geo('New York', n: 5)
  def self.geo(
    position,
    country: 'us',
    language: 'en',
    n: 10,
    open_timeout: DEFAULT_OPEN_TIMEOUT,
    read_timeout: DEFAULT_READ_TIMEOUT,
    user_agent: DEFAULT_USER_AGENT,
    raise_on_error: true
  )
    location = position.to_s.strip
    raise ArgumentError, 'position must not be blank' if location.empty?

    encoded = encode_path_segment(location)
    url = "#{GEO_RSS}#{encoded}?#{fill_country_lang_params(country, language)}"
    limited_items(url, n, open_timeout: open_timeout, read_timeout: read_timeout, user_agent: user_agent, raise_on_error: raise_on_error)
  end

  # Search Google News for a query string with optional date filters.
  #
  # @param query [String] search query
  # @param country [String] ISO country code
  # @param language [String] ISO language code
  # @param n [Integer, nil] maximum number of articles to return (`nil` returns all; `<= 0` returns `[]`)
  # @param when_period [String, nil] relative age filter matching `\A\d+[hdmy]\z` (e.g. `"1h"`, `"7d"`, `"1m"`, `"1y"`)
  # @param after [String, Time, Date, nil] include articles published after this date (`YYYY-MM-DD` or `#strftime`)
  # @param before [String, Time, Date, nil] include articles published before this date (`YYYY-MM-DD` or `#strftime`)
  # @param open_timeout [Numeric] connection timeout in seconds
  # @param read_timeout [Numeric] read timeout in seconds
  # @param user_agent [String] HTTP User-Agent header
  # @param raise_on_error [Boolean] raise {FetchError} on failure when `true`, or warn and return `[]` when `false`
  # @return [Array<Hash>] parsed news items
  # @raise [ArgumentError] if `query`, `country`, `language`, `when_period`, `after`, or `before` is invalid
  # @raise [FetchError] if fetching or parsing fails and `raise_on_error` is `true`
  #
  # @example Search articles from the last 7 days
  #   GoogleNews.search('Ruby', when_period: '7d', n: 5)
  #
  # @example Search articles in a date range
  #   GoogleNews.search('Ruby', after: '2026-12-01', before: '2026-12-28', n: 5)
  def self.search(
    query,
    country: 'us',
    language: 'en',
    n: 10,
    when_period: nil,
    after: nil,
    before: nil,
    open_timeout: DEFAULT_OPEN_TIMEOUT,
    read_timeout: DEFAULT_READ_TIMEOUT,
    user_agent: DEFAULT_USER_AGENT,
    raise_on_error: true
  )
    base_query = query.to_s.strip
    raise ArgumentError, 'query must not be blank' if base_query.empty?

    full_query = build_search_query(base_query, when_period: when_period, after: after, before: before)
    encoded = URI.encode_www_form_component(full_query)
    url = "#{SEARCH_RSS}#{encoded}&#{fill_country_lang_params(country, language)}"
    limited_items(url, n, open_timeout: open_timeout, read_timeout: read_timeout, user_agent: user_agent, raise_on_error: raise_on_error)
  end

  # Search Google News for articles from a specific website domain (and optional subpath or keyword query).
  #
  # Leading `http://` or `https://` schemes and trailing slashes are normalized before issuing the `site:` query.
  #
  # @param site [String] domain or URL (e.g. `"bbc.com"`, `"https://www.bbc.com/news/"`)
  # @param query [String, nil] optional extra keyword query to combine with `site:`
  # @param country [String] ISO country code
  # @param language [String] ISO language code
  # @param n [Integer, nil] maximum number of articles to return (`nil` returns all; `<= 0` returns `[]`)
  # @param when_period [String, nil] relative age filter matching `\A\d+[hdmy]\z` (e.g. `"1h"`, `"7d"`, `"1m"`, `"1y"`)
  # @param after [String, Time, Date, nil] include articles published after this date (`YYYY-MM-DD` or `#strftime`)
  # @param before [String, Time, Date, nil] include articles published before this date (`YYYY-MM-DD` or `#strftime`)
  # @param open_timeout [Numeric] connection timeout in seconds
  # @param read_timeout [Numeric] read timeout in seconds
  # @param user_agent [String] HTTP User-Agent header
  # @param raise_on_error [Boolean] raise {FetchError} on failure when `true`, or warn and return `[]` when `false`
  # @return [Array<Hash>] parsed news items
  # @raise [ArgumentError] if `site`, `country`, `language`, `when_period`, `after`, or `before` is invalid
  # @raise [FetchError] if fetching or parsing fails and `raise_on_error` is `true`
  #
  # @example Fetch recent articles from a domain
  #   GoogleNews.website('bbc.com', country: 'gb', language: 'en', n: 5)
  #
  # @example Filter a website by keyword and time window
  #   GoogleNews.website('https://www.bbc.com/news/', 'climate', when_period: '7d', n: 5)
  def self.website(
    site,
    query = nil,
    country: 'us',
    language: 'en',
    n: 10,
    when_period: nil,
    after: nil,
    before: nil,
    open_timeout: DEFAULT_OPEN_TIMEOUT,
    read_timeout: DEFAULT_READ_TIMEOUT,
    user_agent: DEFAULT_USER_AGENT,
    raise_on_error: true
  )
    normalized_site = normalize_site(site)
    extra_query = query.to_s.strip
    base_query = extra_query.empty? ? "site:#{normalized_site}" : "site:#{normalized_site} #{extra_query}"
    full_query = build_search_query(base_query, when_period: when_period, after: after, before: before)
    encoded = URI.encode_www_form_component(full_query)
    url = "#{SEARCH_RSS}#{encoded}&#{fill_country_lang_params(country, language)}"
    limited_items(url, n, open_timeout: open_timeout, read_timeout: read_timeout, user_agent: user_agent, raise_on_error: raise_on_error)
  end

  def self.fill_country_lang_params(country, language)
    c = country.to_s.strip.upcase
    l = language.to_s.strip.downcase
    raise ArgumentError, 'country must not be blank' if c.empty?
    raise ArgumentError, 'language must not be blank' if l.empty?

    "hl=#{URI.encode_www_form_component("#{l}-#{c}")}&gl=#{URI.encode_www_form_component(c)}&ceid=#{URI.encode_www_form_component("#{c}:#{l}")}"
  end
  private_class_method :fill_country_lang_params

  def self.encode_path_segment(value)
    URI.encode_www_form_component(value).gsub('+', '%20')
  end
  private_class_method :encode_path_segment

  def self.normalize_site(site)
    normalized = site.to_s.strip
    raise ArgumentError, 'site must not be blank' if normalized.empty?

    normalized = normalized.sub(%r{\Ahttps?://}i, '').sub(%r{/+\z}, '')
    raise ArgumentError, 'site must not be blank' if normalized.empty?
    raise ArgumentError, "site must not contain whitespace: #{site.inspect}" if normalized.match?(/\s/)

    normalized
  end
  private_class_method :normalize_site

  def self.build_search_query(base_query, when_period: nil, after: nil, before: nil)
    parts = [base_query]

    unless when_period.nil?
      period = when_period.to_s.strip.downcase
      unless period.match?(WHEN_PERIOD_REGEX)
        raise ArgumentError, "Invalid when_period #{when_period.inspect}. Expected format like '1h', '7d', '1m', or '1y'."
      end

      parts << "when:#{period}"
    end

    parts << "after:#{format_date_param(after, name: 'after')}" unless after.nil?
    parts << "before:#{format_date_param(before, name: 'before')}" unless before.nil?

    parts.join(' ')
  end
  private_class_method :build_search_query

  def self.format_date_param(value, name:)
    if value.respond_to?(:strftime)
      value.strftime('%Y-%m-%d')
    else
      date_str = value.to_s.strip
      match = DATE_STRING_REGEX.match(date_str)
      raise ArgumentError, "Invalid #{name} date #{value.inspect}. Expected YYYY-MM-DD or Date/Time object." unless match

      year = match[1].to_i
      month = match[2].to_i
      day = match[3].to_i
      parsed = begin
        Time.utc(year, month, day)
      rescue ArgumentError
        raise ArgumentError, "Invalid #{name} date #{value.inspect}. Expected a valid calendar date."
      end
      unless parsed.year == year && parsed.month == month && parsed.day == day
        raise ArgumentError, "Invalid #{name} date #{value.inspect}. Expected a valid calendar date."
      end

      date_str
    end
  end
  private_class_method :format_date_param

  def self.limited_items(url, n, open_timeout:, read_timeout:, user_agent:, raise_on_error:)
    limit = n.nil? ? nil : n.to_i
    return [] if !limit.nil? && limit <= 0

    items = fetch_rss(url, open_timeout: open_timeout, read_timeout: read_timeout, user_agent: user_agent)
    limit.nil? ? items : items.first([limit, items.size].min)
  rescue FetchError => e
    raise if raise_on_error

    warn "[GoogleNews] #{e.message}"
    []
  rescue *FETCH_ERRORS => e
    message = "Failed to fetch #{url}: #{e.class}: #{e.message}"
    raise FetchError.new(message, url: url, original_error: e) if raise_on_error

    warn "[GoogleNews] #{message}"
    []
  end
  private_class_method :limited_items

  def self.fetch_rss(url, open_timeout:, read_timeout:, user_agent:)
    uri = URI.parse(url)
    raise URI::InvalidURIError, "Unsupported URI scheme in #{url.inspect}" unless uri.is_a?(URI::HTTP)

    content = uri.open('User-Agent' => user_agent, open_timeout: open_timeout, read_timeout: read_timeout).read
    feed = RSS::Parser.parse(content, false)
    raise FetchError.new("Invalid or empty RSS feed from #{url}", url: url) if feed.nil?

    (feed.items || []).map { |item| item_to_hash(item) }
  end
  private_class_method :fetch_rss

  def self.item_to_hash(item)
    {
      title: item.title,
      link: extract_link(item),
      pub_date: (item.respond_to?(:pubDate) ? item.pubDate : nil),
      source: extract_source_name(item),
      source_url: extract_source_url(item),
      guid: extract_guid(item),
      descriptions: (item.respond_to?(:description) ? parse_description(item.description) : []),
      raw_item: item
    }
  end
  private_class_method :item_to_hash

  def self.extract_link(item)
    item.respond_to?(:link) ? item.link : nil
  end
  private_class_method :extract_link

  def self.extract_source_name(item)
    return nil unless item.respond_to?(:source) && item.source

    item.source.respond_to?(:content) ? item.source.content : item.source.to_s
  end
  private_class_method :extract_source_name

  def self.extract_source_url(item)
    return nil unless item.respond_to?(:source) && item.source && item.source.respond_to?(:url)

    item.source.url
  end
  private_class_method :extract_source_url

  def self.extract_guid(item)
    return nil unless item.respond_to?(:guid) && item.guid

    item.guid.respond_to?(:content) ? item.guid.content : item.guid.to_s
  end
  private_class_method :extract_guid

  def self.parse_description(description)
    return [] if description.nil?

    html = description.to_s
    return [] if html.strip.empty?

    doc = Nokogiri::HTML.fragment(html)
    news_items = []
    if doc.at_css('ol')
      doc.css('ol li').each do |li|
        entry = extract_description_entry(li)
        news_items << entry if entry
      end
    else
      entry = extract_description_entry(doc)
      news_items << entry if entry
    end
    news_items
  end
  private_class_method :parse_description

  def self.extract_description_entry(node)
    a_tag = node.at_css('a')
    font_tag = node.at_css('font')
    return nil unless a_tag || font_tag

    {
      title: a_tag ? a_tag.text : nil,
      link: a_tag ? a_tag['href'] : nil,
      author: font_tag ? font_tag.text : nil
    }
  end
  private_class_method :extract_description_entry
end
