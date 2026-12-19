# frozen_string_literal: true

require "rails_helper"

# Cuando Buda falla, el cliente recibe un 502 genérico: ni el status de Buda,
# ni el mensaje de Faraday, ni detalles de red.
RSpec.describe "POST /api/v1/portfolios/value cuando Buda falla", type: :request do
  let(:payload) { { portfolio: { "BTC" => 1 }, fiat_currency: "CLP" }.to_json }
  let(:headers) { { "Content-Type" => "application/json" } }

  def expect_generic_bad_gateway
    post "/api/v1/portfolios/value", params: payload, headers: headers

    expect(response).to have_http_status(:bad_gateway)
    expect(JSON.parse(response.body)).to eq("error" => "no se pudo obtener precios desde Buda")
  end

  it "no filtra el status ni el body de error de Buda" do
    stub_request(:get, BudaStubs::TICKERS_URL).to_return(status: 500, body: "stack trace interno de Buda")

    expect_generic_bad_gateway
  end

  it "no filtra detalles de red en un timeout" do
    stub_request(:get, BudaStubs::TICKERS_URL).to_timeout

    expect_generic_bad_gateway
  end

  it "responde 502 (no 500) si Buda devuelve un JSON con otra forma" do
    stub_request(:get, BudaStubs::TICKERS_URL).to_return(status: 200, body: { error: "mantención" }.to_json)

    expect_generic_bad_gateway
  end
end
