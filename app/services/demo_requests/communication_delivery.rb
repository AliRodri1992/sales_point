# frozen_string_literal: true

module DemoRequests
  class CommunicationDelivery
    def initialize(intent, payload)
      @intent = intent
      @request = intent.demo_request
      @payload = payload
    end

    def call
      return false unless @request.available_for_notification?

      case @payload.fetch('kind')
      when 'confirmation' then deliver_confirmation
      when 'twenty_four_hours', 'one_hour' then deliver_reminder
      when 'assigned', 'status_changed' then deliver_assignment
      else false
      end
    end

    private

    def current_schedule?
      @request.scheduled? && @request.scheduled_at&.future? &&
        @request.scheduled_at.to_i == @payload['scheduled_at']
    end

    def deliver_confirmation
      return false unless current_schedule?

      DemoRequestMailer.with(demo_request: @request, locale: @request.locale).scheduled.deliver_now
      @request.activities.create!(user: @intent.user, action: 'confirmation_sent')
      true
    end

    def deliver_reminder
      return false unless current_schedule?

      DemoRequestReminderJob.perform_now(@request.id, @payload.fetch('kind'), @payload.fetch('scheduled_at'))
      true
    end

    def deliver_assignment
      return false unless @request.status == @payload['status']
      return false unless @request.assigned_to_id == @payload['assignee_id']

      assignee = DemoRequests::Access.assignees.find_by(id: @payload['assignee_id'])
      return false unless assignee

      send_assignment(assignee)
      true
    end

    def send_assignment(assignee)
      DemoRequestMailer.with(
        demo_request: @request, assignee:, actor: @intent.user,
        action: @payload.fetch('kind'), locale: assignee.language&.code || @payload.fetch('locale')
      ).workflow_update.deliver_now
    end
  end
end
