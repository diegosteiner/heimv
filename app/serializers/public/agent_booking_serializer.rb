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
  end
end
