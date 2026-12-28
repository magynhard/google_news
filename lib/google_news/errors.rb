# frozen_string_literal: true

module GoogleNews
  # Base error class for all errors raised by {GoogleNews}.
  #
  # @example Rescuing any GoogleNews error
  #   begin
  #     GoogleNews.topic('UNKNOWN')
  #   rescue GoogleNews::Error => e
  #     e.message
  #   end
  class Error < StandardError; end

  # Raised when an unsupported topic name is passed to {GoogleNews.topic}.
  #
  # @example Passing an unknown topic
  #   GoogleNews.topic('UNKNOWN')
  #   # raises GoogleNews::InvalidTopicError
  class InvalidTopicError < Error; end

  # Raised when fetching or parsing a Google News RSS feed fails.
  #
  # @example Inspecting a fetch failure
  #   begin
  #     GoogleNews.headlines(open_timeout: 0.001)
  #   rescue GoogleNews::FetchError => e
  #     [e.url, e.original_error.class]
  #   end
  class FetchError < Error
    # @return [String, nil] the RSS feed URL that failed
    attr_reader :url

    # @return [Exception, nil] the underlying network or parser exception
    attr_reader :original_error

    # Create a new FetchError.
    #
    # @param message [String, nil] human-readable error description
    # @param url [String, nil] the RSS feed URL that failed
    # @param original_error [Exception, nil] the underlying exception, if any
    #
    # @example
    #   err = GoogleNews::FetchError.new('Timed out', url: 'https://news.google.com/rss')
    #   err.url
    #   # => "https://news.google.com/rss"
    def initialize(message = nil, url: nil, original_error: nil)
      super(message)
      @url = url
      @original_error = original_error
    end
  end
end
