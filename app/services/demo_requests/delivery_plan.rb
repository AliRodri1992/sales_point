# frozen_string_literal: true

module DemoRequests
  # Store work in the same transaction as the commercial update. A failed enqueue
  # leaves a pending intent that the recovery job can enqueue again.
  class DeliveryPlan
    def initialize(request, actor)
      @request = request
      @actor = actor
      @previous_status = request.status
      @previous_assignee = request.assigned_to_id
      @intents = []
    end

    def record
      record_schedule if schedule_changed?
      record_assignment if assignment_changed?
    end

    def enqueue
      @intents.each { |intent| self.class.enqueue(intent) }
    end

    def self.enqueue(intent)
      run_at = Time.zone.at(JSON.parse(intent.details).fetch('run_at'))
      DemoRequestCommunicationJob.set(wait_until: run_at).perform_later(intent.id)
    rescue StandardError => e
      Rails.logger.error("[DemoRequestCommunication] Enqueue failed for intent #{intent.id}: #{e.class}")
    end

    private

    def schedule_changed?
      @request.scheduled? && (@previous_status != 'scheduled' || @request.saved_change_to_scheduled_at?)
    end

    def assignment_changed?
      @request.assigned_to_id.present? &&
        (@previous_assignee != @request.assigned_to_id || @previous_status != @request.status)
    end

    def record_schedule
      record_intent('confirmation', Time.current)
      { 'twenty_four_hours' => 24.hours, 'one_hour' => 1.hour }.each do |window, interval|
        due = @request.scheduled_at - interval
        record_intent(window, due) if due.future?
      end
    end

    def record_assignment
      action = @previous_assignee == @request.assigned_to_id ? 'status_changed' : 'assigned'
      record_intent(action, Time.current)
    end

    def record_intent(kind, run_at)
      details = {
        kind:,
        run_at: run_at.to_i,
        scheduled_at: @request.scheduled_at&.to_i,
        status: @request.status,
        assignee_id: @request.assigned_to_id,
        locale: I18n.locale.to_s
      }
      @intents << @request.activities.create!(user: @actor, action: 'communication_pending', details: details.to_json)
    end
  end
end
