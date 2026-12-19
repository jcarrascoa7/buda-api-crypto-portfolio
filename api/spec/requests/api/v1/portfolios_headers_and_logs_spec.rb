# frozen_string_literal: true

require "rails_helper"

RSpec.describe "POST /api/v1/portfolios/value: cabeceras y logs", type: :request do
  before do
    stub_buda_tickers
    post "/api/v1/portfolios/value", params: { portfolio: { "BTC" => 0.5 }, fiat_currency: "CLP" }.to_json,
                                     headers: { "Content-Type" => "application/json" }
  end

  it "responde JSON que el navegador no ejecuta ni enmarca" do
    expect(response.headers["Content-Security-Policy"]).to eq("default-src 'none'; frame-ancestors 'none'")
    expect(response.headers["X-Frame-Options"]).to eq("DENY")
    expect(response.headers["X-Content-Type-Options"]).to eq("nosniff")
  end

  it "no escribe las tenencias del portafolio en los logs" do
    expect(request.filtered_parameters["portfolio"]).to eq("[FILTERED]")
    expect(request.filtered_parameters["fiat_currency"]).to eq("CLP")
  end
end
