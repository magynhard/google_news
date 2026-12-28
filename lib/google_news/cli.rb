# frozen_string_literal: true

require 'json'
require 'optparse'
require 'time'
require_relative '../google_news'

module GoogleNews
  # Command-line interface for {GoogleNews}.
  #
  # @example Run from Ruby with custom streams
  #   require 'stringio'
  #   out = StringIO.new
  #   err = StringIO.new
  #   GoogleNews::CLI.run(['--version'], stdout: out, stderr: err)
  #   # => 0
  class CLI
    # Supported CLI output formats.
    FORMATS = %w[json pretty text].freeze

    # Execute the CLI with the given arguments and output streams.
    #
    # @param args [Array<String>] command-line arguments (defaults to `ARGV`)
    # @param stdout [#puts] output stream for results, help, and version text
    # @param stderr [#puts] error stream for diagnostics
    # @return [Integer] process exit code (`0` on success, `1` on error)
    #
    # @example Print the CLI version
    #   GoogleNews::CLI.run(['--version'])
    #   # => 0
    #
    # @example Print help text
    #   GoogleNews::CLI.run(['--help'])
    #   # => 0
    def self.run(args = ARGV, stdout: $stdout, stderr: $stderr)
      options = {
        country: 'us',
        language: 'en',
        n: 10,
        format: 'json'
      }
      early_exit = nil

      opt_parser = build_parser(options) do |text|
        stdout.puts text
        early_exit = 0
      end

      argv = args.dup
      opt_parser.parse!(argv)
      return early_exit unless early_exit.nil?

      raise ArgumentError, "Unexpected arguments: #{argv.join(' ')}" unless argv.empty?

      validate_options!(options)
      items = fetch_items(options)
      stdout.puts format_output(items, options[:format])
      0
    rescue OptionParser::ParseError, GoogleNews::Error, ArgumentError => e
      stderr.puts "Error: #{e.message}"
      1
    end

    def self.build_parser(options, &on_early_exit)
      OptionParser.new do |opts|
        opts.banner = 'Usage: google_news [options]'

        opts.on('-t', '--topic TOPIC', "Fetch news for a topic (#{GoogleNews::TOPICS.join(', ')})") do |topic|
          options[:topic] = topic
        end

        opts.on('-g', '--geo LOCATION', 'Fetch news for a location name (e.g. "Berlin", "New York")') do |location|
          options[:geo] = location
        end

        opts.on('-k', '--keyword QUERY', '--search QUERY', 'Search news articles by keyword') do |query|
          options[:keyword] = query
        end

        opts.on('-w', '--website SITE', '-s', '--source SITE', 'Fetch news from a website domain (e.g. "bbc.com")') do |site|
          options[:website] = site
        end

        opts.on('-c', '--country CODE', 'ISO country code (default: us)') do |country|
          options[:country] = country
        end

        opts.on('-l', '--language CODE', 'ISO language code (default: en)') do |language|
          options[:language] = language
        end

        opts.on('-n', '--number N', '--n N', Integer, 'Number of articles to fetch (default: 10)') do |n|
          options[:n] = n
        end

        opts.on('--when PERIOD', 'Relative age filter for search/website (e.g. 1h, 7d, 1m, 1y)') do |period|
          options[:when_period] = period
        end

        opts.on('--after DATE', 'Include search/website articles after YYYY-MM-DD') do |date|
          options[:after] = date
        end

        opts.on('--before DATE', 'Include search/website articles before YYYY-MM-DD') do |date|
          options[:before] = date
        end

        opts.on('-f', '--format FORMAT', "Output format: #{FORMATS.join(', ')} (default: json)") do |format|
          options[:format] = format.to_s.strip.downcase
        end

        opts.on('-v', '--version', 'Show version') do
          on_early_exit.call("google_news #{GoogleNews::VERSION}")
        end

        opts.on('-h', '--help', 'Show this help message') do
          on_early_exit.call(opts.to_s)
        end
      end
    end
    private_class_method :build_parser

    def self.validate_options!(options)
      unless FORMATS.include?(options[:format])
        raise ArgumentError, "Invalid format #{options[:format].inspect}. Expected one of: #{FORMATS.join(', ')}."
      end

      modes = []
      modes << :topic if options[:topic]
      modes << :geo if options[:geo]
      modes << :search_or_website if options[:keyword] || options[:website]

      if modes.size > 1
        raise ArgumentError, 'Options --topic, --geo, and --keyword/--website are mutually exclusive.'
      end

      has_date_filter = options[:when_period] || options[:after] || options[:before]
      if has_date_filter && !modes.include?(:search_or_website)
        raise ArgumentError, 'Options --when, --after, and --before require --keyword/--search or --website/--source.'
      end
    end
    private_class_method :validate_options!

    def self.fetch_items(options)
      common = {
        country: options[:country],
        language: options[:language],
        n: options[:n]
      }

      if options[:topic]
        GoogleNews.topic(options[:topic], **common)
      elsif options[:geo]
        GoogleNews.geo(options[:geo], **common)
      elsif options[:website]
        GoogleNews.website(
          options[:website],
          options[:keyword],
          **common,
          when_period: options[:when_period],
          after: options[:after],
          before: options[:before]
        )
      elsif options[:keyword]
        GoogleNews.search(
          options[:keyword],
          **common,
          when_period: options[:when_period],
          after: options[:after],
          before: options[:before]
        )
      else
        GoogleNews.headlines(**common)
      end
    end
    private_class_method :fetch_items

    def self.serialize_item(item)
      pub_date = item[:pub_date]
      formatted_date = if pub_date.respond_to?(:iso8601)
                         pub_date.respond_to?(:utc) ? pub_date.utc.iso8601 : pub_date.iso8601
                       else
                         pub_date
                       end

      {
        title: item[:title],
        link: item[:link],
        pub_date: formatted_date,
        source: item[:source],
        source_url: item[:source_url],
        guid: item[:guid],
        descriptions: item[:descriptions]
      }
    end
    private_class_method :serialize_item

    def self.format_output(items, format)
      serialized = items.map { |item| serialize_item(item) }

      case format
      when 'json'
        JSON.generate(serialized)
      when 'pretty'
        JSON.pretty_generate(serialized)
      when 'text'
        format_text(serialized)
      else
        raise ArgumentError, "Invalid format #{format.inspect}. Expected one of: #{FORMATS.join(', ')}."
      end
    end
    private_class_method :format_output

    def self.format_text(serialized)
      return 'No news articles found.' if serialized.empty?

      serialized.each_with_index.map do |item, index|
        lines = ["#{index + 1}. #{item[:title]}"]
        meta = [item[:source], item[:pub_date]].compact.reject(&:empty?)
        lines << "   #{meta.join(' | ')}" unless meta.empty?
        lines << "   #{item[:link]}" if item[:link]
        lines.join("\n")
      end.join("\n\n")
    end
    private_class_method :format_text
  end
end
