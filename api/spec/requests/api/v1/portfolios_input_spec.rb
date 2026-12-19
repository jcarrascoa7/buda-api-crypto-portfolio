# frozen_string_literal: true

require "rails_helper"

# Validación estricta de la entrada: todo input inválido se rechaza con 422
# antes de llamar a Buda, y solo se aceptan los campos esperados.
RSpec.describe "POST /api/v1/portfolios/value: validación de entrada", type: :request do
  let(:headers) { { "Content-Type" => "application/json" } }

  before { stub_buda_tickers }

  def post_value(body)
    post "/api/v1/portfolios/value", params: body.is_a?(String) ? body : body.to_json, headers: headers
  end

  def error_message
    JSON.parse(response.body)["error"]
  end

  def expect_rejected_without_calling_buda(message)
    expect(response).to have_http_status(:unprocessable_content)
    expect(error_message).to eq(message)
    expect(a_request(:get, BudaStubs::TICKERS_URL)).not_to have_been_made
  end

  it "rechaza un portfolio que no es un objeto" do
    post_value(portfolio: "BTC", fiat_currency: "CLP")
    expect_rejected_without_calling_buda("portfolio es requerido")

    post_value(portfolio: [ 1, 2 ], fiat_currency: "CLP")
    expect_rejected_without_calling_buda("portfolio es requerido")
  end

  it "rechaza símbolos que no son letras o números (p. ej. rutas)" do
    post_value(portfolio: { "BTC/../../users" => 1 }, fiat_currency: "CLP")
    expect_rejected_without_calling_buda("símbolo inválido en portfolio: usa de 1 a 10 letras o números")
  end

  it "rechaza un fiat_currency con caracteres fuera de la lista blanca" do
    post_value(portfolio: { "BTC" => 1 }, fiat_currency: "CLP/../../markets")
    expect_rejected_without_calling_buda("fiat_currency inválido: usa de 2 a 10 letras o números")
  end

  it "rechaza un fiat_currency que no es texto" do
    post_value(portfolio: { "BTC" => 1 }, fiat_currency: { "a" => 1 })
    expect_rejected_without_calling_buda("fiat_currency es requerido")
  end

  it "rechaza un portfolio con más de 50 criptomonedas" do
    portfolio = (1..51).to_h { |i| [ "C#{i}", 1 ] }
    post_value(portfolio: portfolio, fiat_currency: "CLP")
    expect_rejected_without_calling_buda("portfolio no puede tener más de 50 criptomonedas")
  end

  it "rechaza cantidades que no son finitas (1e400 se parsea como Infinity)" do
    post_value('{"portfolio":{"BTC":1e400},"fiat_currency":"CLP"}')
    expect_rejected_without_calling_buda("cantidad de 'BTC' en portfolio excede el máximo permitido")
  end

  it "rechaza cantidades sobre el máximo" do
    post_value(portfolio: { "BTC" => 10**30 }, fiat_currency: "CLP")
    expect_rejected_without_calling_buda("cantidad de 'BTC' en portfolio excede el máximo permitido")
  end

  it "ignora campos que el cliente no debe controlar" do
    post_value(portfolio: { "BTC" => 1 }, fiat_currency: "CLP", total: 1, details: [], usd_total: 1)

    expect(response).to have_http_status(:ok)
    expect(JSON.parse(response.body)).to eq(
      "total" => 60_000_000.0,
      "fiat_currency" => "CLP",
      "details" => [ { "symbol" => "BTC", "amount" => 1.0, "price" => 60_000_000.0, "value" => 60_000_000.0 } ]
    )
  end
end
