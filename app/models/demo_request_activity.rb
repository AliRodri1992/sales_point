# frozen_string_literal: true

class DemoRequestActivity < ApplicationRecord
  ACTIONS = %w[
    created
    status_changed
    assigned
    note_added
    contact_registered
    follow_up_scheduled
    demo_outcome_recorded
    converted
    reminder_sent
    confirmation_sent
    communication_pending
    communication_completed
    communication_skipped
  ].freeze

  belongs_to :demo_request
  belongs_to :user, optional: true

  INTERNAL_ACTIONS = %w[communication_pending communication_completed communication_skipped].freeze

  scope :visible_history, -> { where.not(action: INTERNAL_ACTIONS) }

  validates :action, presence: true, inclusion: { in: ACTIONS }
end
