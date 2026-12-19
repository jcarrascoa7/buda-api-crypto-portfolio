# Rechaza con 413 los bodies sobre el límite antes de que Rails los lea o
# los parsee. Con Content-Length basta mirarlo; un body chunked (sin
# Content-Length) se lee hasta el límite + 1 byte. Puma aplica el mismo
# límite (config/puma.rb); esto protege también con otros servidores y en
# los tests.
class RequestBodyLimit
  # Un portafolio de 50 criptomonedas ocupa ~2 KB.
  MAX_BYTES = 16 * 1024

  def initialize(app, max_bytes: MAX_BYTES)
    @app = app
    @max_bytes = max_bytes
  end

  def call(env)
    if env["CONTENT_LENGTH"].present?
      return too_large if env["CONTENT_LENGTH"].to_i > @max_bytes
    elsif env["HTTP_TRANSFER_ENCODING"].present? && env["rack.input"]
      body = env["rack.input"].read(@max_bytes + 1).to_s
      return too_large if body.bytesize > @max_bytes

      env["rack.input"] = StringIO.new(body)
      env["CONTENT_LENGTH"] = body.bytesize.to_s
    end

    @app.call(env)
  end

  private

  def too_large
    body = { error: "body demasiado grande (máximo #{@max_bytes / 1024} KB)" }.to_json
    [ 413, { "content-type" => "application/json; charset=utf-8" }, [ body ] ]
  end
end
