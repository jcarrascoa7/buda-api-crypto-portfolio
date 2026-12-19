module Api
  module V1
    class PortfoliosController < ApplicationController
      wrap_parameters false

      # Límite por IP, en memoria del proceso (Render corre una sola instancia).
      RATE_LIMIT_STORE = ActiveSupport::Cache::MemoryStore.new
      RATE_LIMIT_PER_MINUTE = 30

      rate_limit to: RATE_LIMIT_PER_MINUTE, within: 1.minute, store: RATE_LIMIT_STORE,
                 with: -> { render_too_many_requests }

      def value
        result = PortfolioValuation.new(
          portfolio: valuation_params[:portfolio],
          fiat_currency: valuation_params[:fiat_currency]
        ).call

        render json: result, status: :ok
      rescue PortfolioValuation::ValidationError, PortfolioValuation::MarketNotFoundError => e
        render json: { error: e.message }, status: :unprocessable_entity
      rescue BudaClient::ApiError => e
        render json: { error: e.message }, status: :bad_gateway
      end

      private

      def render_too_many_requests
        response.set_header("Retry-After", "60")
        render json: { error: "demasiadas solicitudes, intenta de nuevo en un minuto" }, status: :too_many_requests
      end

      # Lista blanca: solo estos dos campos llegan al servicio. `portfolio: {}`
      # acepta cualquier clave; PortfolioValuation valida símbolos y montos.
      def valuation_params
        @valuation_params ||= params.permit(:fiat_currency, portfolio: {}).to_h
      end
    end
  end
end
