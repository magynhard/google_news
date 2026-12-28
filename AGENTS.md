# Repository Instructions

## Setup And Checks

- Run the offline RSpec test suite with `bundle exec rspec` (or `bundle exec rake test`). Specs tagged `live: true` are excluded by default.
- Run live Google News integration specs with `LIVE_TESTS=1 bundle exec rspec --tag live`.
- Validate the optional RBS type signatures with `bundle exec rake rbs` (runs `rbs -I sig validate`).
- Do not commit `Gemfile.lock` (gitignored).

## Architecture And Conventions

- `lib/google_news.rb` is the main module (`GoogleNews`) exposing `headlines`, `topic`, `geo`, `search`, and `website`. Keep all internal helper methods declared private via `private_class_method`.
- `lib/google_news/errors.rb` defines `GoogleNews::Error`, `GoogleNews::InvalidTopicError`, and `GoogleNews::FetchError`.
- `lib/google_news/cli.rb` defines `GoogleNews::CLI.run(args = ARGV, stdout: $stdout, stderr: $stderr)`, returning an Integer exit code without calling `exit`. `bin/google_news` delegates to it.
- Keep `sig/google_news.rbs` synchronized with public methods, constants, and error classes; `spec/rbs_spec.rb` enforces this.
- All public methods, constants/version, and error classes carry YARD documentation with `@example` blocks.
- Keep `doc/_assets/` tracked when updating `.gitignore` (generated API docs under `/doc/*` stay ignored).

## Packaging

- `google_news.gemspec` uses `git ls-files -z` and excludes `spec/` and `AGENTS.md`, so commit new tracked files (e.g. `sig/`, `lib/google_news/errors.rb`, `doc/_assets/`) before running `gem build`.
- `nokogiri`, `open-uri`, and `rss` are runtime dependencies.
