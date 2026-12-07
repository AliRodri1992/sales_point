# frozen_string_literal: true

require 'rails_helper'
require Rails.root.join('db/seeds/demo_request_examples')

RSpec.describe DemoRequestExamples, type: :model do
  let(:assignee) { create(:user) }
  let(:examples) { DemoRequest.where('email LIKE ?', 'delta-demo-request-%@example.invalid') }

  it 'creates eighteen validated examples across all statuses without sending notifications' do
    expect(DemoRequestNotification).not_to receive(:with)
    expect(DemoRequestMailer).not_to receive(:with)
    expect(DemoRequestReminderJob).not_to receive(:set)

    described_class.seed!(assignees: [assignee])

    expect(examples.count).to eq(18)
    expect(examples.group(:status).count).to eq(DemoRequest.statuses.keys.index_with { 3 })
    expect(examples.distinct.pluck(:business_type)).to match_array(DemoRequest::BUSINESS_TYPES)
    expect(examples.distinct.pluck(:locale)).to match_array(%w[es en ko])
    expect(examples.all?(&:valid?)).to be(true)
    expect(examples.scheduled.where('scheduled_at > ?', Time.current).count).to eq(3)
    expect(examples.where('next_follow_up_at < ?', Time.current).count).to eq(3)
    expect(examples.where('next_follow_up_at > ?', Time.current).count).to eq(3)
    expect(examples.where(assigned_to: assignee)).to exist
    expect(examples.where(assigned_to: nil)).to exist
    expect(DemoRequestActivity.where(demo_request: examples, action: 'created').count).to eq(18)
  end

  it 'preserves existing requests, manual edits and soft deletions when rerun' do
    described_class.seed!
    edited = examples.pending.first!
    retired = examples.pending.last!
    edited.update!(message: 'Manual change')
    retired.destroy!
    ids = DemoRequest.with_deleted.order(:id).pluck(:id)

    expect { described_class.seed! }.not_to change(DemoRequestActivity, :count)
    expect(DemoRequest.with_deleted.order(:id).pluck(:id)).to eq(ids)
    expect(edited.reload.message).to eq('Manual change')
    expect(DemoRequest.with_deleted.find(retired.id).deleted_at).to be_present
  end

  it 'does not create synthetic leads in production' do
    allow(Rails).to receive(:env).and_return(ActiveSupport::StringInquirer.new('production'))

    expect { described_class.seed! }.not_to change(DemoRequest, :count)
  end
end
