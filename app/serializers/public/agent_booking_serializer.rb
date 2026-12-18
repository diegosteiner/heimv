# frozen_string_literal: true

module Public
  class AgentBookingSerializer < ApplicationSerializer
    DEFAULT_INCLUDES = %w[booking booking.occupancies booking.occupancies.home booking.organisation].join(',')

    identifier :id
    fields :booking_agent_ref, :booking_agent_id, :via
    association :booking, blueprint: Public::BookingSerializer

    field :booking_agent_name do |agent_booking|
      agent_booking&.booking_agent&.name
    end

    field :links do |agent_booking|
      org = agent_booking.organisation
      locale = I18n.locale
      format = agent_booking.via

      if agent_booking.via_json?
        {
          edit: edit_api_v1_agent_booking_url(agent_booking.token || agent_booking.to_param, org:, locale:),
          show: api_v1_agent_booking_url(agent_booking.token || agent_booking.to_param, org:, locale:)
        }
      else
        {
          edit: edit_public_agent_booking_url(agent_booking.token || agent_booking.to_param, org:, locale:, format:),
          show: edit_public_agent_booking_url(agent_booking.token, org:, locale:, format:)
        }
      end
    end

    view :agent_booking_callback do
      association :booking, blueprint: Public::BookingSerializer
    end

    view :api do
      excludes :id, :via, :booking, :booking_agent_name
      fields :accepted_request, :booking_agent_code, :booking_agent_ref, :committed_request, :remarks,
             :tenant_email, :tenant_infos, :token, :created_at, :updated_at, :booking_agent_id,
             :begins_at, :ends_at, :approximate_headcount, :occupiable_ids, :booking_category_id,
             :deadline, :booking_state

      field :links do |agent_booking|
        org = agent_booking.organisation
        locale = I18n.locale
        id = agent_booking.token || agent_booking.to_param
        action_url = lambda do |action|
          next unless agent_booking.booking.booking_flow.booking_agent_action(action)&.invokable?(current_user: nil)

          invoke_action_api_v1_agent_booking_url(id, action_id: action, org:, locale:)
        end

        {
          update: api_v1_agent_booking_url(id, org:, locale:),
          commit: action_url.call(:commit_booking_agent_request),
          cancel: action_url.call(:cancel)
        }
      end
    end
  end
end
