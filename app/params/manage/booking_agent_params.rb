# frozen_string_literal: true

module Manage
  class BookingAgentParams < ApplicationParams
    def self.permitted_keys
      %i[name code email address provision request_deadline_minutes max_open_requests]
    end
  end
end
