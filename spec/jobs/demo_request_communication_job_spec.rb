# frozen_string_literal: true

require 'rails_helper'

RSpec.describe DemoRequestCommunicationJob, type: :job do
  let(:request) { create(:demo_request, status: :scheduled, scheduled_at: 3.days.from_now) }

  def intent_for(record, kind: 'confirmation')
    record.activities.create!(
      action: 'communication_pending',
      details: { kind:, run_at: Time.current.to_i, scheduled_at: record.scheduled_at.to_i,
                 status: record.status, assignee_id: nil, locale: 'en' }.to_json
    )
  end

  it 'sends confirmation once even when the same intent is processed twice' do
    intent = intent_for(request)
    expect { described_class.perform_now(intent.id) }.to change { ActionMailer::Base.deliveries.size }.by(1)
    expect { described_class.perform_now(intent.id) }.not_to change { ActionMailer::Base.deliveries.size }
    expect(intent.reload.action).to eq('communication_completed')
    expect(request.activities.where(action: 'confirmation_sent').count).to eq(1)
  end

  it 'skips a replaced appointment' do
    intent = intent_for(request)
    request.update!(scheduled_at: 4.days.from_now)

    expect { described_class.perform_now(intent.id) }.not_to change { ActionMailer::Base.deliveries.size }
    expect(intent.reload.action).to eq('communication_skipped')
  end

  it 'recovers a due intent without enqueuing future intents' do
    intent = intent_for(request)
    future = intent_for(request)
    future.update!(details: JSON.parse(future.details).merge('run_at' => 1.day.from_now.to_i).to_json)

    expect { DemoRequestCommunicationRecoveryJob.perform_now }
      .to have_enqueued_job(described_class).with(intent.id)
    expect(enqueued_jobs).not_to include(a_hash_including(job: described_class, args: [future.id]))
  end
end
