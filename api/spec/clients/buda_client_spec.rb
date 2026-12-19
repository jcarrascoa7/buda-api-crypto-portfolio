# frozen_string_literal: true

require "rails_helper"

RSpec.describe BudaClient do
  subject(:client) { described_class.new }

  let(:url) { BudaStubs::TICKERS_URL }

  def stub_tickers_response(body, status: 200)
    stub_request(:get, url).to_return(status: status, body: body, headers: { "Content-Type" => "application/json" })
  end

  it "ignora tickers malformados en vez de romper toda la valorización" do
    stub_tickers_response({
      tickers: [
        { market_id: "BTC-CLP", last_price: [ "60000000.0", "CLP" ] },
        { market_id: "NEW-CLP", last_price: nil },
        { market_id: "BAD-CLP", last_price: [ "no-es-numero", "CLP" ] },
        "no-es-un-objeto"
      ]
    }.to_json)

    expect(client.fetch_tickers).to eq("BTC-CLP" => 60_000_000.0)
  end

  it "rechaza una respuesta sin la lista de tickers" do
    stub_tickers_response({ tickers: nil }.to_json)

    expect { client.fetch_tickers }.to raise_error(BudaClient::ApiError, "no se pudo obtener precios desde Buda")
  end

  it "rechaza una respuesta con más de 8 niveles de anidación" do
    stub_tickers_response({ tickers: [ [ [ [ [ [ [ [ [ 1 ] ] ] ] ] ] ] ] ] }.to_json)

    expect { client.fetch_tickers }.to raise_error(BudaClient::ApiError, "no se pudo obtener precios desde Buda")
  end

  it "corta una respuesta de más de 1 MB" do
    stub_tickers_response(buda_tickers_body + (" " * 1.megabyte))

    expect { client.fetch_tickers }.to raise_error(BudaClient::ApiError, "no se pudo obtener precios desde Buda")
  end
end
