# frozen_string_literal: true

class DemoRequestCommunicationRecoveryJob < ApplicationJob
  queue_as :default

  def perform
    DemoRequestActivity.where(action: 'communication_pending').find_each do |intent|
      next if JSON.parse(intent.details).fetch('run_at') > Time.current.to_i

      DemoRequests::DeliveryPlan.enqueue(intent)
    end
  end
end
