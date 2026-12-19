# frozen_string_literal: true

require "rails_helper"

# Límites de tamaño y profundidad del body JSON, antes de que Rails lo parsee.
RSpec.describe "POST /api/v1/portfolios/value: límites del body", type: :request do
  include_context "errores como en producción"

  let(:headers) { { "Content-Type" => "application/json", "Accept" => "application/json" } }

  before { stub_buda_tickers }

  it "responde 413 a un body de más de 16 KB sin parsearlo ni llamar a Buda" do
    body = { portfolio: { "BTC" => 1 }, fiat_currency: "CLP" }.to_json + (" " * 16.kilobytes)

    post "/api/v1/portfolios/value", params: body, headers: headers

    expect(response).to have_http_status(:content_too_large)
    expect(JSON.parse(response.body)).to eq("error" => "body demasiado grande (máximo 16 KB)")
    expect(a_request(:get, BudaStubs::TICKERS_URL)).not_to have_been_made
  end

  it "responde 400 a un JSON con más de 4 niveles de anidación" do
    post "/api/v1/portfolios/value", params: '{"portfolio":{"BTC":[[[1]]]},"fiat_currency":"CLP"}', headers: headers

    expect(response).to have_http_status(:bad_request)
    expect(JSON.parse(response.body)).to eq("status" => 400, "error" => "Bad Request")
    expect(a_request(:get, BudaStubs::TICKERS_URL)).not_to have_been_made
  end

  it "responde 400 a JSON malformado y muy anidado (el vector del CVE-2026-143945) sin caerse" do
    post "/api/v1/portfolios/value", params: "[" * 5_000, headers: headers

    expect(response).to have_http_status(:bad_request)
    expect(JSON.parse(response.body)).to eq("status" => 400, "error" => "Bad Request")
  end
end
