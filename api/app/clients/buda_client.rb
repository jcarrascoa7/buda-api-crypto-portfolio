class BudaClient
  # Host y ruta fijos: nada del input del cliente llega a la URL.
  BASE_URL = "https://www.buda.com/api/v2"
  TIMEOUT = 5
  # /tickers pesa unos pocos KB; más que esto no es una respuesta legítima.
  MAX_RESPONSE_BYTES = 1024 * 1024
  MAX_JSON_NESTING = 8
  # Todas las valorizaciones comparten los precios por unos segundos: sin
  # importar cuánto tráfico reciba la API, el proceso pide /tickers a lo más
  # una vez cada TICKERS_TTL.
  TICKERS_TTL = 5.seconds
  TICKERS_CACHE = ActiveSupport::Cache::MemoryStore.new

  class ApiError < StandardError
    def initialize(message = "no se pudo obtener precios desde Buda")
      super
    end
  end

  class InvalidResponse < StandardError; end

  def initialize
    @conn = Faraday.new(url: BASE_URL) do |f|
      f.options.timeout = TIMEOUT
      f.options.open_timeout = TIMEOUT
      f.response :raise_error
    end
  end

  def fetch_tickers
    TICKERS_CACHE.fetch("tickers", expires_in: TICKERS_TTL) { fetch_tickers_from_buda }
  end

  private

  def fetch_tickers_from_buda
    body = get_json("tickers")
    tickers = body["tickers"] if body.is_a?(Hash)
    raise InvalidResponse, "la respuesta no trae la lista de tickers" unless tickers.is_a?(Array)

    tickers.each_with_object({}) do |ticker, prices|
      market_id, price = parse_ticker(ticker)
      prices[market_id] = price if market_id
    end
  rescue Faraday::Error, JSON::ParserError, InvalidResponse => e
    # El detalle queda en el log del servidor; el cliente recibe un mensaje genérico.
    Rails.logger.warn("[BudaClient] #{e.class}: #{e.message}")
    raise ApiError
  end

  # Lee la respuesta por partes y corta apenas supera MAX_RESPONSE_BYTES.
  def get_json(path)
    body = +""
    @conn.get(path) do |request|
      request.options.on_data = proc do |chunk, received_bytes|
        raise InvalidResponse, "respuesta de más de #{MAX_RESPONSE_BYTES} bytes" if received_bytes > MAX_RESPONSE_BYTES

        body << chunk
      end
    end
    JSON.parse(body, max_nesting: MAX_JSON_NESTING)
  end

  # Un ticker malformado (p. ej. un mercado nuevo sin last_price) se ignora en
  # vez de romper la valorización de todos los demás.
  def parse_ticker(ticker)
    return unless ticker.is_a?(Hash)

    market_id = ticker["market_id"]
    last_price = ticker["last_price"]
    return unless market_id.is_a?(String) && last_price.is_a?(Array)

    price = Float(last_price.first, exception: false)
    [ market_id, price ] if price&.finite? && price >= 0
  end
end
