# frozen_string_literal: true

# En test Rails muestra errores detallados (consider_all_requests_local). Con
# este contexto los errores se manejan como en producción: respuesta genérica.
RSpec.shared_context "errores como en producción" do
  around do |example|
    env_config = Rails.application.env_config
    original = env_config["action_dispatch.show_detailed_exceptions"]
    env_config["action_dispatch.show_detailed_exceptions"] = false
    example.run
  ensure
    env_config["action_dispatch.show_detailed_exceptions"] = original
  end
end
