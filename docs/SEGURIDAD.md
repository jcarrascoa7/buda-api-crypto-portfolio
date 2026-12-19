# Seguridad

Resumen de la auditoría de seguridad de diciembre de 2026 y de los controles que tiene la API. Cada control tiene specs en `api/spec` que fallan si se quita.

## Superficie

| Ruta | Qué es |
|---|---|
| `POST /api/v1/portfolios/value` | Único endpoint de la API. Sin autenticación, sin base de datos, sin sesiones ni cookies. |
| `GET /up` | Health check de Rails. |
| `GET /api-docs` | Swagger UI y `swagger.yaml` (documentación pública). |

No hay subida de archivos, ni base de datos (`active_record` no se carga), ni IDs en las URLs.

## Controles

| Vector | Control | Dónde | Spec |
|---|---|---|---|
| Asignación masiva (CWE-915) | `params.permit(:fiat_currency, portfolio: {})`; la respuesta se calcula en el servidor | `PortfoliosController` | `portfolios_input_spec.rb` |
| Entrada inválida (CWE-20) | Símbolos `[A-Z0-9]{1,10}`, fiat `[A-Z0-9]{2,10}`, máx. 50 criptomonedas, cantidades finitas en `(0, 1e15]`; se valida antes de llamar a Buda | `PortfolioValuation` | `portfolios_input_spec.rb` |
| Body gigante | 413 sobre 16 KB, con o sin `Content-Length` (middleware y Puma) | `lib/middleware/request_body_limit.rb`, `config/puma.rb` | `portfolios_body_limits_spec.rb`, `request_body_limit_spec.rb`, `puma_spec.rb` |
| JSON muy anidado (CVE-2026-143945 es de V8/Node; Ruby no está afectado) | `JSON.parse(..., max_nesting: 4)` para los params; nunca `JSON.load` | `config/initializers/json_parameter_parser.rb` | `portfolios_body_limits_spec.rb` |
| SSRF / inyección en la URL | Host y ruta fijos (`https://www.buda.com/api/v2/tickers`); el input solo se usa como clave de un Hash y además pasa por la lista blanca | `BudaClient` | `portfolios_spec.rb` (WebMock bloquea cualquier otro host) |
| Respuesta de Buda | Lectura por partes cortada a 1 MB, `max_nesting: 8`, forma validada, tickers malformados ignorados, timeouts de 5 s | `BudaClient` | `buda_client_spec.rb` |
| Fuga de detalles en errores | 502 con mensaje genérico (el detalle va al log); en producción `consider_all_requests_local = false` | `BudaClient`, `production.rb` | `portfolios_buda_errors_spec.rb`, `portfolios_body_limits_spec.rb` |
| Martillar a Buda / abuso | 30 valorizaciones por minuto por IP (429 + `Retry-After`); precios compartidos 5 s (≤ 1 llamada a Buda cada 5 s por proceso) | `PortfoliosController`, `BudaClient` | `portfolios_rate_limit_spec.rb` |
| TLS | `assume_ssl` + `force_ssl`: HSTS de 2 años (Render termina TLS y redirige a HTTPS) | `production.rb` | `config/production_spec.rb` |
| Host header / DNS rebinding | `config.hosts` = `RENDER_EXTERNAL_HOSTNAME`, hostname conocido y `APP_HOSTS`; `/up` excluido | `production.rb` | `config/production_spec.rb` |
| Cabeceras | `Content-Security-Policy: default-src 'none'; frame-ancestors 'none'`, `X-Frame-Options: DENY`, `nosniff` | `application.rb` | `portfolios_headers_and_logs_spec.rb` |
| Superficie innecesaria | ActionCable no se carga (antes montaba `/cable`) | `application.rb` | `config/production_spec.rb` |
| Datos privados en logs | `portfolio` filtrado en los logs | `filter_parameter_logging.rb` | `portfolios_headers_and_logs_spec.rb` |
| Dependencias | Ruby 3.4.13; `bundler-audit` y Brakeman en cada PR y cada lunes | `.github/workflows/ci.yml` | CI |
| Secretos | `config/master.key` nunca se commiteó (historial revisado); `RAILS_MASTER_KEY` y `SECRET_KEY_BASE` viven en Render | `.gitignore` | — |
| CORS | Sin `rack-cors`: los navegadores de otros orígenes no pueden leer las respuestas | — | — |

## Al cambiar el código

- **Nuevas llamadas a Buda**: si alguna vez un símbolo o un fiat va dentro de la URL (p. ej. `markets/#{market_id}/ticker`), debe pasar antes por `SYMBOL_FORMAT`/`FIAT_FORMAT`. Además, `USDT-CLP` y los demás pares ya vienen en `/tickers`, así que conviene tomarlos de ahí en vez de hacer otra llamada.
- **Nada de enviar datos a terceros**: las valorizaciones contienen las tenencias de los usuarios. WebMock hace fallar cualquier spec que intente salir a un host no simulado.
- **Errores**: no devuelvas `e.message` de librerías al cliente; usa un mensaje fijo y deja el detalle en `Rails.logger`.

## Configuración en Render

- `RAILS_MASTER_KEY` (manual) y `SECRET_KEY_BASE` (generado) se configuran en Render, nunca en el repo.
- Si agregas un dominio propio, súmalo en `APP_HOSTS` (separado por comas) o Rails responderá 403.
- El límite por IP usa `request.remote_ip`: tras desplegar, confirma en los logs que aparece la IP real del cliente.

## Verificación local

```bash
cd api
bundle exec rspec
bin/bundler-audit check --update
bin/brakeman --quiet --no-pager --exit-on-warn
```
