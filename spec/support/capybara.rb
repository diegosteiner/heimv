# frozen_string_literal: true

Capybara.register_driver :selenium_chrome do |app|
  options = Selenium::WebDriver::Chrome::Options.new
  options.add_preference(:browser, set_download_behavior: { behavior: 'allow' })
  options.add_preference(:download, prompt_for_download: false, default_directory: '/tmp/downloads')
  options.add_preference(:'autofill.profile_enabled', false)

  options.add_argument('--window-size=1280,1024')
  options.add_argument('--no-default-browser-check')
  options.add_argument('--disable-search-engine-choice-screen')
  options.add_argument('--disable-backgrounding-occluded-windows')
  options.add_argument('--no-sandbox')
  # options.add_argument('--headless=new') if ENV['CI'].present?
  options.add_argument('--use-angle=swiftshader')
  # see https://github.com/teamcapybara/capybara/issues/2800

  Capybara::Selenium::Driver.new(app, browser: :remote, capabilities: [options],
                                      url: "http://#{ENV.fetch('SELENIUM_HOST', nil)}/wd/hub")
end

Capybara.register_driver :selenium_firefox do |app|
  options = Selenium::WebDriver::Firefox::Options.new
  options.add_argument('--width=1280')
  options.add_argument('--height=1024')
  Capybara::Selenium::Driver.new(app, browser: :remote, capabilities: [options],
                                      url: "http://#{ENV.fetch('SELENIUM_HOST', nil)}/wd/hub")
end

Capybara.run_server = ENV['E2E_SERVER_PORT'].present?
Capybara.server_port = ENV.fetch('E2E_SERVER_PORT', nil)
Capybara.server_host = '0.0.0.0'
Capybara.app_host = "http://#{ENV.fetch('E2E_TARGET_HOST', nil)}" if ENV['E2E_TARGET_HOST'].present?
Capybara.default_driver = :"selenium_#{ENV.fetch('SELENIUM_BROWSER', 'chrome')}"
Capybara.default_max_wait_time = 10

# TODO: See https://github.com/teamcapybara/capybara/issues/2865
Capybara::Selenium::Driver::ChromeDriver.prepend(Module.new do
  private

  def execute_cdp(cmd, params = {})
    return super unless cmd == 'Storage.clearDataForOrigin' && params[:origin] == '*'

    types = params[:storageTypes].to_s.split(',')
    super('Network.clearBrowserCookies') if types.delete('cookies')

    origin = Capybara.current_session.server&.base_url
    super(cmd, params.merge(origin:, storageTypes: types.join(','))) if origin && types.any?
  end
end)
