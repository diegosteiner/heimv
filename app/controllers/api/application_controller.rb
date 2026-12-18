# frozen_string_literal: true

module Api
  class ApplicationController < ::ApplicationController
    wrap_parameters false

    before_action :require_organisation!
    before_action :ensure_json_request!

    skip_forgery_protection

    rescue_from ActionController::ParameterMissing, with: :parameter_missing
    rescue_from ActiveRecord::RecordNotFound, with: :record_not_found

    private

    def current_ability
      @current_ability ||= Ability::Public.new(current_user, current_organisation)
    end

    def ensure_json_request!
      render_error :bad_request, 'JSON format required', status: :bad_request unless request.format.json?
    end

    def require_organisation!
      raise ActiveRecord::RecordNotFound if current_organisation.blank?
    end

    def parameter_missing(exception)
      render_error :bad_request, exception.message, status: :bad_request
    end

    def record_not_found
      render_error :not_found, 'Not found', status: :not_found
    end

    def render_error(code, message, status:, details: nil)
      render json: Api::ErrorSerializer.render({
                                                 code:,
                                                 error: message,
                                                 details: details.presence
                                               }), status:
    end

    def error_details(resource)
      details = resource.errors.messages
      if resource.respond_to?(:booking) && resource.booking.present?
        details = details.merge(resource.booking.errors.messages.transform_keys { |key| :"booking.#{key}" })
      end

      details.presence
    end
  end
end
