# frozen_string_literal: true

require "rails_helper"

RSpec.describe RequestBodyLimit do
  let(:app) { ->(env) { [ 200, {}, [ env["rack.input"].read ] ] } }
  let(:middleware) { described_class.new(app, max_bytes: 10) }

  def chunked_env(body)
    env = Rack::MockRequest.env_for("/", method: "POST", input: body)
    env.delete("CONTENT_LENGTH")
    env["HTTP_TRANSFER_ENCODING"] = "chunked"
    env
  end

  it "rechaza un body chunked (sin Content-Length) sobre el límite" do
    status, = middleware.call(chunked_env("x" * 11))

    expect(status).to eq(413)
  end

  it "deja pasar un body chunked dentro del límite, intacto" do
    status, _, body = middleware.call(chunked_env("x" * 10))

    expect(status).to eq(200)
    expect(body).to eq([ "x" * 10 ])
  end
end
