module ExitTiming
  LOADED_AT = Process.clock_gettime(Process::CLOCK_MONOTONIC)

  def self.age_at_load
    stat = File.read('/proc/self/stat')
    start_ticks = stat[(stat.rindex(')') + 2)..].split[19].to_i
    File.read('/proc/uptime').split.first.to_f - (start_ticks / 100.0)
  rescue StandardError
    0.0
  end
  AGE_AT_LOAD = age_at_load

  def self.now
    AGE_AT_LOAD + Process.clock_gettime(Process::CLOCK_MONOTONIC) - LOADED_AT
  end

  def self.mark(message)
    $stderr.puts '[exit-timing] %7.3fs %s' % [now, message]
    $stderr.flush
  end

  def self.wrap(owner, method_name, label)
    private_method = owner.private_method_defined?(method_name)
    wrapper = Module.new do
      define_method(method_name) do |*args, **kwargs, &block|
        started = ExitTiming.now
        ExitTiming.mark("#{label} ...")
        begin
          super(*args, **kwargs, &block)
        rescue StandardError, SignalException => e
          ExitTiming.mark("#{label} raised #{e.class}: #{e.message.lines.first&.strip}")
          raise
        ensure
          ExitTiming.mark('%s took %.3fs' % [label, ExitTiming.now - started])
        end
      end
    end
    wrapper.send(:private, method_name) if private_method
    owner.prepend(wrapper)
  end
end

ExitTiming.mark("rails_helper loaded (pid #{Process.pid})")
at_exit { ExitTiming.mark('last at_exit hook done') }

RSpec.configure do |config|
  config.before(:suite) do
    require 'selenium-webdriver'
    ExitTiming.wrap(Selenium::WebDriver::SeleniumManager.singleton_class, :binary_paths, 'Selenium Manager')
    ExitTiming.wrap(Selenium::WebDriver::Driver.singleton_class, :for, 'browser start')
    ExitTiming.wrap(Capybara::Selenium::Driver::ChromeDriver, :reset!, 'reset!')
    ExitTiming.wrap(Capybara::Selenium::Driver, :quit, 'Capybara quit')
    ExitTiming.wrap(Selenium::WebDriver::Remote::Bridge, :quit, 'DELETE session')
    ExitTiming.wrap(Selenium::WebDriver::ServiceManager, :stop, 'chromedriver stop')
    ExitTiming.wrap(Selenium::WebDriver::ServiceManager, :stop_server, 'GET /shutdown')
    ExitTiming.wrap(Selenium::WebDriver::ServiceManager, :stop_process, 'chromedriver TERM/KILL')
    ExitTiming.mark('suite starting')
  end

  config.after(:suite) do
    ExitTiming.mark('suite finished')
    at_exit { ExitTiming.mark('first at_exit hook') }
  end
end
