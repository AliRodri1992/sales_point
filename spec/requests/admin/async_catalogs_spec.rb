# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Administrative asynchronous catalog contract', type: :request do
  let(:organization) { create(:organization) }
  let(:user) { create(:user) }

  before do
    create(:organization_membership, organization:, user:)
    create(:user_role, user:, system_role: create(:system_role, :system, code: 'administrator'))
    sign_in user
  end

  {
    'promotions' => 'admin_promotions_path',
    'price_lists' => 'admin_price_lists_path',
    'taxes' => 'admin_taxes_path',
    'system_roles' => 'system_roles_path',
    'inventory_overview' => 'admin_inventory_overview_path',
    'demo_requests' => 'admin_demo_requests_path',
    'incidents' => 'admin_incidents_path',
    'account_payables' => 'admin_account_payables_path',
    'supplier_invoices' => 'admin_supplier_invoices_path',
    'supplier_payments' => 'admin_supplier_payments_path',
    'supplier_credit_notes' => 'admin_supplier_credit_notes_path'
  }.each do |key, route|
    it "returns the same accessible frame for #{key} on a partial request" do
      frame_id = "#{key}_list"
      get public_send(route), headers: { 'Turbo-Frame' => frame_id }

      expect(response).to have_http_status(:ok)
      document = Nokogiri::HTML(response.body)
      frame = document.at_css("turbo-frame##{frame_id}[data-delta-catalog-frame='true']")
      expect(frame).to be_present
      expect(frame['target']).to eq('_top')
      region = frame.ancestors('[data-controller="skeleton-loading"]').first
      expect(region).to be_present
      expect(region['aria-busy']).to eq('false')
      expect(region.at_css('[data-skeleton-loading-target="placeholder"][hidden]')).to be_present
      expect(region.at_css('[data-skeleton-loading-target="error"][hidden]')).to be_present
    end
  end

  it 'provides a separate frame for the inventory of one branch' do
    branch = create(:branch, organization:)
    get admin_branch_inventories_path(branch), headers: { 'Turbo-Frame' => 'branch_inventories_list' }

    expect(response).to have_http_status(:ok)
    expect(Nokogiri::HTML(response.body).at_css('turbo-frame#branch_inventories_list')).to be_present
  end
end
