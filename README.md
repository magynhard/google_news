<div align="center">
  <img src="doc/_assets/logo.png" alt="google_news logo" width="160">
</div>

# google_news
[![Gem](https://img.shields.io/gem/v/google_news?color=default&style=plastic&logo=ruby&logoColor=red)](https://rubygems.org/gems/google_news)
![downloads](https://img.shields.io/gem/dt/google_news?color=blue&style=plastic)
[![License: MIT](https://img.shields.io/badge/License-MIT-gold.svg?style=plastic&logo=mit)](LICENSE)

> Unofficial Ruby gem and CLI to fetch and parse Google News RSS feeds easily.

Inspired by [google-news-js](https://github.com/DatanewsOrg/google-news-js).

### Contents
* [Features](#features)
* [Installation](#installation)
* [Usage](#usage)
* [Error Handling](#error-handling)
* [Command line](#command-line-usage)
* [Optional RBS Type Signatures](#optional-rbs-type-signatures)
* [Documentation](#documentation)
* [Contributing](#contributing)

<a name="features"></a>
## Features

* Top headlines (`GoogleNews.headlines`)
* Headlines by topic (`GoogleNews.topic` — `WORLD`, `NATION`, `BUSINESS`, `TECHNOLOGY`, `ENTERTAINMENT`, `SPORTS`, `SCIENCE`, `HEALTH`)
* Headlines by geographic location (`GoogleNews.geo`)
* Keyword search (`GoogleNews.search`) with optional `when_period:`, `after:`, and `before:` filters
* Website search (`GoogleNews.website`) with URL normalization, optional keyword query, and date filters
* Rich parsed items including `:source`, `:source_url`, `:guid`, and structured `:descriptions`
* Full CLI with `json`, `pretty`, and `text` output formats
* Optional RBS type signatures in `sig/`

Requires Ruby >= 3.0.

<a name="installation"></a>
## Installation

### Ruby

Add this line to your application's Gemfile:

```ruby
gem 'google_news'
```

And then execute:

    bundle install

### Command line

If you only want the CLI executable:

    gem install google_news

<a name="usage"></a>
## Usage

```ruby
require 'google_news'

# Top headlines (defaults: country: 'us', language: 'en', n: 10)
results = GoogleNews.headlines(n: 5)

# Topic headlines (Symbol or String, case-insensitive)
tech = GoogleNews.topic(:technology, country: 'de', language: 'de', n: 5)

# Geographic location
berlin = GoogleNews.geo('Berlin', country: 'de', language: 'de', n: 5)

# Keyword search with optional time filters
recent = GoogleNews.search('Ruby', when_period: '7d', n: 5)
range  = GoogleNews.search('Ruby', after: '2026-12-01', before: '2026-12-28', n: 5)

# Website search (URLs and trailing slashes are normalized automatically)
bbc = GoogleNews.website('https://www.bbc.com/news/', 'climate', country: 'gb', language: 'en', when_period: '7d', n: 5)
```

Pass `n: nil` to return all items from the feed; `n <= 0` returns `[]` without making an HTTP request.

### Returned item structure

```ruby
{
  title: 'Headline title - Publisher',
  link: 'https://news.google.com/rss/articles/...',
  pub_date: Time.utc(2026, 12, 28, 12, 0, 0),
  source: 'Publisher',
  source_url: 'https://www.publisher.example',
  guid: '...',
  descriptions: [
    {
      title: 'Related article title',
      link: 'https://news.google.com/rss/articles/...',
      author: 'Publisher'
    }
  ],
  raw_item: #<RSS::Rss::Channel::Item ...>
}
```

`:descriptions` is always an `Array` of hashes (empty when a feed item has no anchor/font entries).

### Timeouts & User-Agent

All five methods accept `open_timeout:` (default: `5`), `read_timeout:` (default: `10`), and `user_agent:`:

```ruby
GoogleNews.headlines(n: 5, open_timeout: 3, read_timeout: 8, user_agent: 'MyApp/1.0')
```

<a name="error-handling"></a>
## Error Handling

All custom exceptions inherit from `GoogleNews::Error`:

* `GoogleNews::InvalidTopicError` — raised by `GoogleNews.topic` for unknown topic names.
* `GoogleNews::FetchError` — raised when fetching or parsing the RSS feed fails (HTTP errors, timeouts, DNS/socket errors, TLS errors, invalid URIs, or non-RSS responses). Exposes `#url` and `#original_error`.

Pass `raise_on_error: false` to warn to `stderr` and return `[]` instead of raising `GoogleNews::FetchError`:

```ruby
items = GoogleNews.headlines(n: 5, raise_on_error: false)
```

<a name="command-line-usage"></a>
## Command line

`google_news` prints valid JSON to `stdout` by default (without banners and without `raw_item`; `pub_date` is formatted as UTC ISO-8601). Errors are printed to `stderr` with exit code `1`.

```bash
$ google_news --help
Usage: google_news [options]
    -t, --topic TOPIC                Fetch news for a topic (WORLD, NATION, BUSINESS, TECHNOLOGY, ENTERTAINMENT, SPORTS, SCIENCE, HEALTH)
    -g, --geo LOCATION               Fetch news for a location name (e.g. "Berlin", "New York")
    -k, --keyword, --search QUERY    Search news articles by keyword
    -w, -s, --website, --source SITE Fetch news from a website domain (e.g. "bbc.com")
    -c, --country CODE               ISO country code (default: us)
    -l, --language CODE              ISO language code (default: en)
    -n, --number, --n N              Number of articles to fetch (default: 10)
        --when PERIOD                Relative age filter for search/website (e.g. 1h, 7d, 1m, 1y)
        --after DATE                 Include search/website articles after YYYY-MM-DD
        --before DATE                Include search/website articles before YYYY-MM-DD
    -f, --format FORMAT              Output format: json, pretty, text (default: json)
    -v, --version                    Show version
    -h, --help                       Show this help message
```

### Examples

```bash
# Top 5 US English headlines as compact JSON
google_news -n 5

# Pretty-printed German technology headlines
google_news --topic TECHNOLOGY -c de -l de -n 5 --format pretty

# Human-readable search results from the last 7 days
google_news --keyword Ruby --when 7d -n 5 --format text

# Filter a website by keyword
google_news --website bbc.com --keyword climate -c gb -l en -n 5
```

<a name="optional-rbs-type-signatures"></a>
## Optional RBS Type Signatures

Optional RBS signatures live in `sig/google_news.rbs`. Validate them locally with:

```bash
bundle exec rake rbs
# or
rbs -I sig validate
```

<a name="documentation"></a>
## Documentation

Detailed API documentation is available at [https://www.rubydoc.info/gems/google_news](https://www.rubydoc.info/gems/google_news).

<a name="contributing"></a>
## Contributing

Bug reports and pull requests are welcome on GitHub at https://github.com/magynhard/google_news. This project is intended to be a safe, welcoming space for collaboration, and contributors are expected to adhere to the [Contributor Covenant](http://contributor-covenant.org) code of conduct.
