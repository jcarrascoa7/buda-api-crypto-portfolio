# frozen_string_literal: true

require "webmock/rspec"

# Ningún spec sale a la red: cualquier request HTTP no simulado falla.
WebMock.disable_net_connect!

module BudaStubs
  TICKERS_URL = "https://www.buda.com/api/v2/tickers"

  DEFAULT_PRICES = {
    "BTC-CLP" => "60000000.0",
    "ETH-CLP" => "3000000.0",
    "USDT-CLP" => "950.0",
    "BTC-COP" => "250000000.0",
    "ETH-BTC" => "0.05"
  }.freeze

  def buda_tickers_body(prices = DEFAULT_PRICES)
    tickers = prices.map do |market_id, price|
      quote = market_id.split("-").last
      { market_id: market_id, last_price: [ price, quote ], price_variation_24h: "0.0", price_variation_7d: "0.0" }
    end
    { tickers: tickers }.to_json
  end

  def stub_buda_tickers(prices = DEFAULT_PRICES)
    stub_request(:get, TICKERS_URL)
      .to_return(status: 200, body: buda_tickers_body(prices), headers: { "Content-Type" => "application/json" })
  end
end

RSpec.configure do |config|
  config.include BudaStubs
end

# Cada ejemplo parte sin precios en caché ni conteos de rate limit.
RSpec.configure do |config|
  config.before do
    BudaClient::TICKERS_CACHE.clear
    Api::V1::PortfoliosController::RATE_LIMIT_STORE.clear
  end
end
