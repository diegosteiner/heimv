# frozen_string_literal: true

module Api
  class ErrorSerializer < ApplicationSerializer
    field(:code) { |error| error[:code] }
    field(:error) { |error| error[:error] }
    field(:details, exclude_if_nil: true) { |error| error[:details] }
    field(:retry_after, exclude_if_nil: true) { |error| error[:retry_after] }
  end
end
