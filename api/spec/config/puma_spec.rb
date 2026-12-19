# frozen_string_literal: true

require "rails_helper"
require "puma/configuration"

RSpec.describe "config/puma.rb" do
  it "hace que Puma rechace con 413 bodies sobre el mismo límite que la app" do
    config = Puma::Configuration.new({}, { config_files: [ Rails.root.join("config/puma.rb").to_s ] })
    config.clamp

    expect(config.options[:http_content_length_limit]).to eq(RequestBodyLimit::MAX_BYTES)
  end
end
