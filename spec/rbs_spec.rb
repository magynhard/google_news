# frozen_string_literal: true

require 'spec_helper'
require 'open3'

RSpec.describe 'RBS type signatures' do
  let(:sig_dir) { File.expand_path('../sig', __dir__) }
  let(:sig_file) { File.join(sig_dir, 'google_news.rbs') }

  it 'passes rbs validate cleanly' do
    output, status = Bundler.with_unbundled_env do
      Open3.capture2e('rbs', '-I', sig_dir, 'validate')
    end

    expect(status.exitstatus).to eq(0), "rbs validate failed:\n#{output}"
  end

  it 'declares every public method and error class in sig/google_news.rbs' do
    content = File.read(sig_file)

    GoogleNews.singleton_methods(false).each do |method_name|
      expect(content).to include("def self.#{method_name}:"), "Missing RBS signature for GoogleNews.#{method_name}"
    end

    GoogleNews::CLI.singleton_methods(false).each do |method_name|
      expect(content).to include("def self.#{method_name}:"), "Missing RBS signature for GoogleNews::CLI.#{method_name}"
    end

    %w[Error InvalidTopicError FetchError].each do |error_class|
      expect(content).to include("class #{error_class}"), "Missing RBS declaration for GoogleNews::#{error_class}"
    end
  end
end
