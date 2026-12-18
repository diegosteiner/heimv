# frozen_string_literal: true

module Api
  module V1
    class AgentBookingsController < ApplicationController
      class InvalidBookingAction < StandardError; end
      class BookingActionNotAllowed < StandardError; end

      BOOKING_ACTIONS = %w[commit_booking_agent_request cancel].freeze

      load_and_authorize_resource :agent_booking, except: %i[show edit update create invoke_action]
      before_action :set_agent_booking, only: %i[show edit update invoke_action]
      rescue_from InvalidBookingAction, with: :invalid_booking_action
      rescue_from BookingActionNotAllowed, with: :booking_action_not_allowed

      def show
        render_agent_booking
      end

      def new
        @agent_booking = AgentBooking.new(organisation: current_organisation, via: :json)
        @agent_booking.assign_attributes(agent_booking_params)
        @agent_booking.booking.assign_attributes(booking_params) if booking_params.present?
        process_booking_question_responses
        render_agent_booking
      end

      def edit
        process_booking_question_responses
        render_agent_booking
      end

      def create
        build_agent_booking
        return invalid_booking_agent unless @agent_booking.booking_agent
        return too_many_open_requests if @agent_booking.booking_agent.open_request_limit_reached?

        persist_new_agent_booking
        return if performed?

        render_result(status: :created)
      end

      def update
        process_booking_question_responses
        assign_agent_booking
        persist_agent_booking(:agent_update)
        render_result
      end

      def invoke_action
        action = booking_action
        persist_booking_action(action)
        render_result
      end

      private

      def build_agent_booking
        @agent_booking = AgentBooking.new(organisation: current_organisation)
        assign_agent_booking
        authorize! :create, @agent_booking
      end

      def persist_new_agent_booking
        @agent_booking.booking_agent.with_lock do
          return too_many_open_requests if @agent_booking.booking_agent.open_request_limit_reached?

          @agent_booking.booking&.assign_attributes(transition_to: :open_request, conflict_type: :tentative)
          success = persist_agent_booking(:agent_create)
          raise ActiveRecord::Rollback unless success
        end
      end

      def assign_agent_booking
        @agent_booking.assign_attributes(agent_booking_params.merge(organisation: current_organisation, via: :json))
      end

      def persist_agent_booking(context)
        success = false
        ActiveRecord::Base.transaction do
          success = @agent_booking.save(context:)
          write_booking_log if success
          raise ActiveRecord::Rollback unless success
        end

        success
      end

      def persist_booking_action(action)
        ActiveRecord::Base.transaction do
          raise ActiveRecord::Rollback unless action_successful?(action)

          write_booking_log(action)
          raise ActiveRecord::Rollback unless @agent_booking.valid?(:agent_update)
        end
      end

      def render_result(status: :ok)
        return conflict if occupancy_conflict?

        if @agent_booking.errors.empty? && @agent_booking.booking.errors.empty?
          render_agent_booking(status:)
        else
          render_error :unprocessable_content, 'Invalid request',
                       status: :unprocessable_entity,
                       details: error_details(@agent_booking)
        end
      end

      def occupancy_conflict?
        @agent_booking.booking.errors.details.values.flatten.any? { |detail| detail[:error] == :occupancy_conflict }
      end

      def render_agent_booking(status: :ok)
        render json: Public::AgentBookingSerializer.render(
          @agent_booking,
          view: :api
        ), status:
      end

      def process_booking_question_responses
        responses_params = params
                           &.permit(booking_question_responses_attributes: %i[booking_question_id value])
                           &.fetch(:booking_question_responses_attributes, nil)
        @agent_booking.booking.booking_question_responses = BookingQuestionResponse.process(
          @agent_booking.booking,
          responses_params,
          role: :agent_booking
        )
      end

      def write_booking_log(action = nil)
        Booking::Log.log(@agent_booking.booking, trigger: :booking_agent, action:, user: current_user)
      end

      def set_agent_booking
        @agent_booking = AgentBooking.where(organisation: current_organisation).find_by!(token: params[:id])
        authorize! :update, @agent_booking if %i[update invoke_action].include?(action_name.to_sym)
        authorize! :read, @agent_booking if %i[show edit].include?(action_name.to_sym)
      end

      def booking_action
        key = params[:action_id]&.to_sym
        raise InvalidBookingAction if key.blank?
        raise InvalidBookingAction unless BOOKING_ACTIONS.include?(key.to_s)

        @booking_action ||= @agent_booking.booking.booking_flow.booking_agent_action(key)
        raise BookingActionNotAllowed if @booking_action.blank?

        @booking_action
      end

      def action_successful?(action)
        return true if action.invoke(current_user:)&.success?

        @agent_booking.booking.errors.add(:base, :action_not_allowed)
        false
      end

      def agent_booking_params
        Public::AgentBookingParams.new(params).permitted
      end

      def booking_params
        BookingParams::Create.new(params[:booking]).permitted
      end

      def invalid_booking_agent
        @agent_booking.errors.add(:booking_agent_code, :invalid)
        render_error :forbidden, 'Invalid booking agent code', status: :forbidden,
                                                               details: error_details(@agent_booking)
      end

      def invalid_booking_action
        render_error :forbidden, 'Invalid booking action', status: :forbidden
      end

      def booking_action_not_allowed
        @agent_booking.booking.errors.add(:base, :action_not_allowed)
        render_error :unprocessable_content, 'Invalid request', status: :unprocessable_entity,
                                                                details: error_details(@agent_booking)
      end

      def too_many_open_requests
        render_error :too_many_open_requests, 'Too many open requests', status: :too_many_requests
      end

      def conflict
        render_error :conflict, 'Requested period is no longer available', status: :conflict
      end
    end
  end
end
