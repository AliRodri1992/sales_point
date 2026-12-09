# frozen_string_literal: true

require 'rails_helper'

RSpec.describe DemoRequestPolicy, type: :policy do
  let(:platform) { create(:organization) }
  let(:user) { create(:user) }
  let(:role) { create(:system_role, :system, code: 'administrator') }

  before { allow(DemoRequests::Access).to receive(:organization).and_return(platform) }

  it 'allows administrators in the configured platform organization' do
    create(:organization_membership, organization: platform, user:, account_status: :active)
    create(:user_role, user:, system_role: role, organization: platform)
    CurrentOrganizationAccess.set(organization: platform, enforce_tenant: true) do
      policy = described_class.new(user, DemoRequest)
      expect([policy.index?, policy.show?, policy.update?]).to eq([true, true, true])
      expect(described_class::Scope.new(user, DemoRequest.all).resolve).to eq(DemoRequest.all)
    end
  end

  it 'denies customer administrators' do
    customer = create(:organization)
    create(:organization_membership, organization: customer, user:, account_status: :active)
    create(:user_role, user:, system_role: role, organization: customer)
    CurrentOrganizationAccess.set(organization: customer, enforce_tenant: true) do
      expect(described_class.new(user, DemoRequest).index?).to be false
      expect(described_class::Scope.new(user, DemoRequest.all).resolve).to be_empty
    end
  end

  it 'denies unauthenticated users and fails closed without a configured organization' do
    expect(described_class.new(nil, DemoRequest).index?).to be false
    allow(DemoRequests::Access).to receive(:organization).and_return(nil)
    expect(described_class.new(user, DemoRequest).index?).to be false
  end
end
