# frozen_string_literal: true

require "rails_helper"

# La API no puede servir para martillar a Buda: límite por IP y, para todo el
# tráfico, a lo más una llamada a /tickers cada 5 segundos por proceso.
RSpec.describe "POST /api/v1/portfolios/value: límites de tráfico", type: :request do
  include ActiveSupport::Testing::TimeHelpers

  let(:payload) { { portfolio: { "BTC" => 1 }, fiat_currency: "CLP" }.to_json }

  before { stub_buda_tickers }

  def post_value(ip: "203.0.113.10")
    post "/api/v1/portfolios/value", params: payload,
                                     headers: { "Content-Type" => "application/json", "REMOTE_ADDR" => ip }
  end

  it "responde 429 desde la solicitud 31 de una misma IP en un minuto" do
    30.times do
      post_value
      expect(response).to have_http_status(:ok)
    end

    post_value

    expect(response).to have_http_status(:too_many_requests)
    expect(response.headers["Retry-After"]).to eq("60")
    expect(JSON.parse(response.body)).to eq("error" => "demasiadas solicitudes, intenta de nuevo en un minuto")

    post_value(ip: "198.51.100.20")
    expect(response).to have_http_status(:ok)
  end

  it "llama a Buda a lo más una vez cada 5 segundos, sin importar cuántas IP consulten" do
    5.times { |i| post_value(ip: "198.51.100.#{i}") }
    expect(a_request(:get, BudaStubs::TICKERS_URL)).to have_been_made.once

    travel 6.seconds do
      post_value
    end
    expect(a_request(:get, BudaStubs::TICKERS_URL)).to have_been_made.twice
  end
end
