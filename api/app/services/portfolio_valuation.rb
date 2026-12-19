class PortfolioValuation
  class ValidationError < StandardError; end
  class MarketNotFoundError < StandardError; end

  MAX_ASSETS = 50
  # Más que el suministro total de cualquier cripto listada en Buda.
  MAX_AMOUNT = 1e15
  SYMBOL_FORMAT = /\A[A-Z0-9]{1,10}\z/
  FIAT_FORMAT = /\A[A-Z0-9]{2,10}\z/

  def initialize(portfolio:, fiat_currency:)
    @portfolio = portfolio.is_a?(Hash) ? portfolio : {}
    @fiat = fiat_currency.is_a?(String) ? fiat_currency.strip.upcase : nil
  end

  def call
    validate_input_format!
    tickers = BudaClient.new.fetch_tickers
    available_fiats = extract_fiats(tickers)
    validate_fiat_available!(available_fiats)
    calculate_valuation(tickers)
  end

  private

  # Todo se valida antes de llamar a Buda: un input inválido nunca genera
  # tráfico hacia afuera, y ni símbolos ni fiat pueden llevar `/`, `.` u
  # otros caracteres que alteren una URL.
  def validate_input_format!
    raise ValidationError, "fiat_currency es requerido" if @fiat.nil? || @fiat.empty?
    raise ValidationError, "fiat_currency inválido: usa de 2 a 10 letras o números" unless @fiat.match?(FIAT_FORMAT)
    raise ValidationError, "portfolio es requerido" if @portfolio.empty?
    raise ValidationError, "portfolio no puede tener más de #{MAX_ASSETS} criptomonedas" if @portfolio.size > MAX_ASSETS

    @portfolio.each do |symbol, amount|
      symbol = symbol.to_s.strip.upcase
      raise ValidationError, "símbolo en portfolio no puede estar vacío" if symbol.empty?
      raise ValidationError, "símbolo inválido en portfolio: usa de 1 a 10 letras o números" unless symbol.match?(SYMBOL_FORMAT)
      raise ValidationError, "cantidad de '#{symbol}' en portfolio debe ser mayor a 0" unless amount.is_a?(Numeric) && amount > 0
      raise ValidationError, "cantidad de '#{symbol}' en portfolio excede el máximo permitido" unless amount.to_f.finite? && amount <= MAX_AMOUNT
    end
  end

  def extract_fiats(tickers)
    tickers.keys.map { |market_id| market_id.split("-").last }.uniq.to_set
  end

  def validate_fiat_available!(available_fiats)
    return if available_fiats.include?(@fiat)

    raise ValidationError, "fiat '#{@fiat}' no disponible en Buda"
  end

  def calculate_valuation(tickers)
    details = @portfolio.map do |symbol, amount|
      symbol_str = symbol.to_s.strip.upcase
      amount_f = amount.to_f
      market_id = "#{symbol_str}-#{@fiat}"

      price = tickers[market_id]
      raise MarketNotFoundError, "mercado '#{market_id}' no disponible en Buda" if price.nil?

      value = amount_f * price
      { symbol: symbol_str, amount: amount_f, price: price, value: value }
    end

    total = details.sum { |d| d[:value] }
    { total: total, fiat_currency: @fiat, details: details }
  end
end
