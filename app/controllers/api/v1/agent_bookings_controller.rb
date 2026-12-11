# frozen_string_literal: true

module Api
  module V1
    class AgentBookingsController < ApplicationController
      load_and_authorize_resource :agent_booking, except: %i[show edit update]
      before_action :set_agent_booking, only: %i[show edit update]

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
        @agent_booking.assign_attributes(
          agent_booking_params.merge(organisation: current_organisation, via: :json)
        )
        @agent_booking.booking&.assign_attributes(transition_to: :open_request, conflict_type: :tentative)

        if @agent_booking.save(context: :agent_create)
          write_booking_log
          render_agent_booking(status: :created)
        else
          render json: serialize_errors(@agent_booking), status: :unprocessable_entity
        end
      end

      def update
        process_booking_question_responses
        begin
          @agent_booking.assign_attributes(agent_booking_params.merge(via: :json))
        rescue ActiveRecord::RecordInvalid
          # See https://github.com/rails/rails/issues/17368
        end
        success = @agent_booking.save(context: :agent_update)
        invoke_booking_action
        write_booking_log if success

        if success
          render_agent_booking
        else
          render json: serialize_errors(@agent_booking), status: :unprocessable_entity
        end
      end

      private

      def render_agent_booking(status: :ok)
        render json: Public::AgentBookingSerializer.render(
          @agent_booking,
          include: Public::AgentBookingSerializer::DEFAULT_INCLUDES
        ), status:
      end

      def process_booking_question_responses
        responses_params = params.dig(:agent_booking, :booking_attributes)
                                 &.permit(booking_question_responses_attributes: %i[booking_question_id value])
                                 &.fetch(:booking_question_responses_attributes, nil)
        @agent_booking.booking.booking_question_responses = BookingQuestionResponse.process(
          @agent_booking.booking,
          responses_params,
          role: :agent_booking
        )
      end

      def write_booking_log
        Booking::Log.log(@agent_booking.booking, trigger: :booking_agent, action: booking_action, user: current_user)
      end

      def set_agent_booking
        @agent_booking = AgentBooking.find_by(token: params[:id]) || AgentBooking.find(params[:id])
      end

      def booking_action
        @booking_action ||= @agent_booking.booking.booking_flow.booking_agent_action(params[:booking_action]&.to_sym)
        raise ActiveRecord::RecordNotFound if params[:booking_action].present? && @booking_action.blank?

        @booking_action
      end

      def invoke_booking_action
        result = booking_action&.invoke(current_user:)
        return @agent_booking.booking.errors.add(:base, :action_not_allowed) if booking_action && !result&.success?

        @agent_booking.valid?(:agent_update)
      end

      def agent_booking_params
        Public::AgentBookingParams.new(params[:agent_booking]).permitted
      end

      def booking_params
        BookingParams::Create.new(params[:booking]).permitted
      end
    end
  end
end
