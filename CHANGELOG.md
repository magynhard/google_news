# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [0.2.0] - 2026-12-28

### Added

- Custom error hierarchy in `lib/google_news/errors.rb`: `GoogleNews::Error`, `GoogleNews::InvalidTopicError < GoogleNews::Error`, and `GoogleNews::FetchError < GoogleNews::Error` (with `#url` and `#original_error`).
- Extra RSS item fields: `:source`, `:source_url`, and `:guid`.
- Optional time filters (`when_period:`, `after:`, `before:`) on `GoogleNews.search` and `GoogleNews.website`, plus optional keyword `query` parameter on `GoogleNews.website`.
- Request configuration kwargs on all five public methods: `open_timeout:` (default `5`), `read_timeout:` (default `10`), `user_agent:`, and `raise_on_error:` (default `true`).
- Complete CLI support for `headlines`, `topic`, `geo`, `search`/`keyword`, `website`/`source`, `--when`, `--after`, `--before`, `--format json|pretty|text`, `-v`/`--version`, and proper exit codes (`0`/`1`) with diagnostics on `stderr`.
- Optional RBS type signatures in `sig/google_news.rbs`, validated via `spec/rbs_spec.rb` and `bundle exec rake rbs`.
- Deterministic offline RSpec suite with RSS fixtures in `spec/fixtures/` plus opt-in live integration specs (`LIVE_TESTS=1 bundle exec rspec`).
- Complete YARD documentation with runnable `@example` blocks across `GoogleNews`, `GoogleNews::VERSION`, `GoogleNews::CLI`, and error classes.
- Project logo in `doc/_assets/` (`logo.png` and `logo.svg`) centered in `README.md`.

### Changed

- Corrected Google News RSS URLs and query parameters to canonical `hl=<lang>-<COUNTRY>&gl=<COUNTRY>&ceid=<COUNTRY>:<lang>` format and clean `site:<domain>` queries (removing legacy `google-news-js` parameter bugs `3ahl=`/`-419`).
- Made `GoogleNews.website` normalize leading `http://`/`https://` schemes and trailing slashes while preserving subpaths (e.g. `bbc.com/news`).
- Marked all internal helper methods private via `private_class_method`.
- Raised `required_ruby_version` to `>= 3.0.0`, moved `nokogiri` to runtime dependencies, fixed `changelog_uri`, excluded `AGENTS.md` from packaged gem files, and updated dev dependencies.
- Switched `bin/console` and `rake console` to stdlib `irb`.
- Rewrote `README.md` to reflect actual API and CLI behavior and removed obsolete alpha warnings.

### Fixed

- Fixed missing runtime dependency `nokogiri` causing `LoadError` when installed as a gem.
- Fixed swapped `hl`/`gl` query parameters returning wrong-language feeds when country and language differed (e.g. `country: 'de', language: 'en'`).
- Fixed `parse_description` to use `Nokogiri::HTML.fragment` and return `[]` instead of `nil` or `[{ title: nil, link: nil, author: nil }]` for empty/plain-text descriptions.
- Fixed missing timeout, TLS, system-call, URI, and RSS parser error handling and added `open_timeout` support (with English warning text when `raise_on_error: false`).
- Fixed `geo` path encoding (`%20` instead of `+`) and added blank input validation across methods.
- Fixed CLI outputting an ASCII banner before JSON and leaking `:raw_item` into JSON output.
- Fixed broken offline/lib specs checking `:description` instead of `:descriptions`.
- Removed unused leftover `lib/custom_errors/invalid_key_type_error.rb` and `bin/google_news.bat`.

## [0.1.0]

### Changed

- Refactored headline output to expose parsed `:descriptions` as an `Array` of `Hash` entries instead of a single string.

## [0.0.1]

### Added

- Initial alpha release with basic features.

[0.2.0]: https://github.com/magynhard/google_news/compare/01e46b4...v0.2.0
