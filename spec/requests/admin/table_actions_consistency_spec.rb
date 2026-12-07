# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Promotions-style actions across directories', type: :request do
  let(:organization) { create(:organization) }
  let(:administrator) { create(:user, :english, system_roles: [create(:system_role, :system, code: 'administrator')]) }

  before do
    create(:organization_membership, user: administrator, organization:)
    sign_in administrator
  end

  def expect_table_actions(path)
    get path
    expect(response).to have_http_status(:ok)

    actions = Nokogiri::HTML(response.body).at_css('table tbody tr .delta-table-actions')
    expect(actions).to be_present, "Missing shared actions in #{path}"
    expect(actions.ancestors('table').first.at_css('thead th.delta-table-actions-heading')).to be_present
    expect_accessible_actions(actions)
    actions
  end

  def expect_accessible_actions(actions)
    expect(actions['role']).to eq('group')
    expect(actions['class']).to include('catalog-list-row-actions')
    controls = actions.css('a.delta-table-action, button.delta-table-action')
    expect(controls).not_to be_empty
    controls.each { |control| expect_accessible_control(control) }
  end

  def expect_accessible_control(control)
    expect(control['aria-label']).to be_present
    expect(control.at_css('svg')).to be_present
    expect(control['data-tooltip'].presence || control['title'].presence).to be_present
  end

  it 'reuses the same icon action component across catalog tables' do
    create(:product, organization:)
    create(:category, organization:)
    create(:unit_of_measure, organization:)
    create(:client, organization:)
    create(:supplier, organization:)
    create(:branch, organization:)
    create(:language, code: 'fr', name: 'French', flag_iso: 'fr')

    %i[products categories units_of_measure clients suppliers branches languages users].each do |directory|
      expect_table_actions(public_send("admin_#{directory}_path"))
    end
  end

  it 'keeps supplier row actions identical in desktop and mobile cards' do
    supplier = create(:supplier, organization:)
    get admin_suppliers_path
    document = Nokogiri::HTML(response.body)

    desktop = document.at_css('table tbody tr .delta-table-actions')
    mobile = document.at_css("article[data-supplier-mobile-card='#{supplier.id}'] .delta-table-actions")
    expect(desktop).to be_present
    expect(mobile).to be_present
    expect(desktop.css('.delta-table-action').pluck('aria-label'))
      .to eq(mobile.css('.delta-table-action').pluck('aria-label'))
  end

  it 'offers accessible view, edit and archive controls for draft price lists' do
    create(:currency, code: 'MXN')
    post admin_price_lists_path, params: { price_list: { name: 'Wholesale', currency: 'MXN' } }
    expect(response).to have_http_status(:see_other)

    actions = expect_table_actions(admin_price_lists_path)
    expect(actions.css('a.delta-table-action').length).to eq(2)
    expect(actions.at_css('button.delta-table-action--danger')).to be_present
    expect(actions.at_css('button.delta-table-action--danger')['data-tooltip'])
      .to eq(I18n.t('admin.price_lists_ui.actions.archive'))
  end
end
