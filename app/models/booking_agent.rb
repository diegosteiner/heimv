# frozen_string_literal: true

# == Schema Information
#
# Table name: booking_agents
#
#  id                       :bigint           not null, primary key
#  address                  :text
#  code                     :string
#  email                    :string
#  max_open_requests        :integer
#  name                     :string
#  provision                :decimal(, )
#  request_deadline_minutes :integer          default(14400)
#  wehbook_url              :string
#  created_at               :datetime         not null
#  updated_at               :datetime         not null
#  organisation_id          :bigint           not null
#

class BookingAgent < ApplicationRecord
  OPEN_REQUEST_STATES = %w[booking_agent_request awaiting_tenant].freeze

  alias_attribute :webhook_url, :wehbook_url

  has_many :bookings, through: :agent_bookings
  has_many :agent_bookings, inverse_of: :booking_agent,
                            dependent: :nullify
  belongs_to :organisation, inverse_of: :booking_agents

  normalizes :email, with: ->(email) { email.presence && EmailAddress.normal(email) }

  validates :name, :code, :email, presence: true
  validates :code, uniqueness: { scope: %i[organisation_id] }
  validates :max_open_requests, numericality: { only_integer: true, greater_than: 0 }, allow_nil: true
  validate do
    errors.add(:email, :invalid) unless email.nil? || EmailAddress.valid?(email, host_validation: :syntax)
  end

  def to_s
    name
  end

  def locale
    organisation&.locale || I18n.locale
  end

  def open_requests
    agent_bookings.joins(:booking).where(bookings: { booking_state_cache: OPEN_REQUEST_STATES })
  end

  def open_request_limit_reached?
    max_open_requests.present? && open_requests.count >= max_open_requests
  end
end
