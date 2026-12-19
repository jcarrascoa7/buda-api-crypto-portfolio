module Api
  module V1
    class PortfoliosController < ApplicationController
      wrap_parameters false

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

      # Lista blanca: solo estos dos campos llegan al servicio. `portfolio: {}`
      # acepta cualquier clave; PortfolioValuation valida símbolos y montos.
      def valuation_params
        @valuation_params ||= params.permit(:fiat_currency, portfolio: {}).to_h
      end
    end
  end
end
