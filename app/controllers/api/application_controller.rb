# frozen_string_literal: true

module Api
  class ApplicationController < ::ApplicationController
    before_action :require_organisation!
    before_action :ensure_json_request!

    skip_forgery_protection

    rescue_from ActionController::ParameterMissing, with: :unprocessable_entity

    private

    def current_ability
      @current_ability ||= Ability::Public.new(current_user, current_organisation)
    end

    def serialize_errors(resource)
      { errors: resource.errors.messages }
    end

    def ensure_json_request!
      render json: { error: 'JSON format required' }, status: :not_acceptable unless request.format.json?
    end

    def require_organisation!
      raise ActiveRecord::RecordNotFound if current_organisation.blank?
    end

    def not_found
      render json: { error: 'Not found' }, status: :not_found
    end

    def unauthorized
      render json: { error: 'Unauthorized' }, status: :forbidden
    end

    def invalid_request
      render json: { error: 'Invalid request' }, status: :bad_request
    end

    def unprocessable_entity(exception)
      render json: { error: exception.message }, status: :unprocessable_entity
    end
  end
end
