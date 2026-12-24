module Whatsapp
  class DisconnectDeviceJob < ApplicationJob
    queue_with_priority 1
    queue_as :default

    def perform(*); end
  end
end
