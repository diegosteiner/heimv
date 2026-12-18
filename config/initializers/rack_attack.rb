# frozen_string_literal: true

Rack::Attack.cache.store = Rails.cache

Rack::Attack.throttle('api/ip', limit: 100, period: 1.minute) do |request|
  request.ip if request.path.match?(%r{\A/[^/]+/api/})
end

Rack::Attack.throttled_responder = lambda do |request|
  retry_after = (request.env['rack.attack.match_data'][:period] || 60).to_i
  headers = {
    'Content-Type' => 'application/json',
    'Retry-After' => retry_after.to_s
  }

  body = Api::ErrorSerializer.render(
    code: 'rate_limited',
    error: 'Too many requests',
    retry_after:
  )

  [429, headers, [body]]
end
