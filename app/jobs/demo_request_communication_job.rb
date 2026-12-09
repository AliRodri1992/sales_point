# frozen_string_literal: true

class DemoRequestCommunicationJob < ApplicationJob
  queue_as :default

  def perform(intent_id)
    intent = DemoRequestActivity.find_by(id: intent_id)
    return unless intent&.demo_request

    intent.demo_request.with_lock do
      process_intent(intent.reload)
    end
  end

  private

  def process_intent(intent)
    return unless intent.action == 'communication_pending'

    payload = JSON.parse(intent.details)
    return if payload.fetch('run_at') > Time.current.to_i

    result = DemoRequests::CommunicationDelivery.new(intent, payload).call
    intent.update!(action: result ? 'communication_completed' : 'communication_skipped')
  end
end
