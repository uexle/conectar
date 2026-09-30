if defined?(ReActionView)
  ReActionView.configure do |config|
    config.intercept_erb = ENV["HERB_DEV"] == "1"
    config.debug_mode = ENV["HERB_DEV"] == "1"
    config.dev_server_port = 8592
  end
end
