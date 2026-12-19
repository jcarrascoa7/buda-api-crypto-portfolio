# frozen_string_literal: true

require "rails_helper"
require "open3"

# Arranca la app con RAILS_ENV=production en otro proceso y le hace requests
# a través de todo el stack de middlewares, como lo haría el proxy de Render.
RSpec.describe "Configuración de producción" do
  PROBE = <<~'RUBY'
    require "rack/mock"

    def call(url, method: "GET", host: nil, **env)
      env = Rack::MockRequest.env_for(url, method: method, input: '{"portfolio":{},"fiat_currency":"CLP"}',
                                           "CONTENT_TYPE" => "application/json", **env)
      env["HTTP_HOST"] = host || URI(url).host
      status, headers, body = Rails.application.call(env)
      body.close if body.respond_to?(:close)
      { "status" => status, "headers" => headers.to_h.transform_keys(&:downcase) }
    end

    result = {
      "api" => call("https://api.example.onrender.com/api/v1/portfolios/value", method: "POST"),
      "otro_host" => call("https://api.example.onrender.com/api/v1/portfolios/value", method: "POST", host: "evil.example"),
      "health_check" => call("http://10.0.0.5/up"),
      "rutas" => Rails.application.routes.routes.map { |route| route.path.spec.to_s }
    }
    puts "PROBE#{result.to_json}"
  RUBY

  def boot_production
    env = {
      "RAILS_ENV" => "production",
      "SECRET_KEY_BASE_DUMMY" => "1",
      "RAILS_LOG_LEVEL" => "fatal",
      "RENDER_EXTERNAL_HOSTNAME" => "api.example.onrender.com"
    }
    stdout, stderr, status = Open3.capture3(env, "bin/rails", "runner", PROBE, chdir: Rails.root.to_s)
    line = stdout.lines.find { |l| l.start_with?("PROBE") }
    raise "la app no arrancó en producción:\n#{stderr}" unless status.success? && line

    JSON.parse(line.delete_prefix("PROBE"))
  end

  before(:all) { @probe = boot_production }

  let(:probe) { @probe }

  it "envía HSTS (Render termina TLS y redirige HTTP a HTTPS)" do
    expect(probe.dig("api", "status")).to eq(422)
    expect(probe.dig("api", "headers", "strict-transport-security")).to eq("max-age=63072000; includeSubDomains")
  end

  it "rechaza un Host que no es el del servicio (DNS rebinding / Host header)" do
    expect(probe.dig("otro_host", "status")).to eq(403)
  end

  it "deja /up fuera de la verificación de Host para los health checks" do
    expect(probe.dig("health_check", "status")).to eq(200)
  end

  it "no monta ActionCable (/cable) porque la API no lo usa" do
    expect(probe["rutas"]).not_to include(a_string_starting_with("/cable"))
  end
end
