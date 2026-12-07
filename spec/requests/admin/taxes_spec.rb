# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Admin::Taxes', type: :request do
  include Devise::Test::IntegrationHelpers

  let(:user) { create(:user, status: 'active') }
  let(:organization) { create(:organization) }
  let(:country) do
    Country.find_or_create_by!(iso_alpha2: 'MX') do |record|
      record.assign_attributes(name: 'México', iso_alpha3: 'MEX', iso_numeric: '484')
    end
  end
  let(:vat) { SatTax.create!(code: '002', description: 'IVA', allows_transfer: true) }
  let(:attributes) { { country_id: country.id, sat_tax_id: vat.id, code: 'IVA16', name: 'IVA 16%', rate: '0.16' } }

  before do
    create(:organization_membership, user:, organization:)
    role = create(:system_role, :system)
    create(:user_role, user:, system_role: role)
    GranularPermissionCatalog.sync!
    codes = GranularPermissionCatalog::ACTIONS.map { |action| "taxes.#{action}" }
    Permission.where(code: codes).find_each do |permission|
      create(:system_role_permission, system_role: role, permission:)
    end
    sign_in user
  end

  it 'shows an initial empty state without paging or sort controls' do
    get admin_taxes_path
    expect(response).to have_http_status(:ok)
    document = Nokogiri::HTML(response.body)
    expect(document.at_css('.promotion-directory-empty')).to be_present
    expect(document.at_css('#tax_sort')).to be_nil
    expect(document.at_css('#taxes_per_page')).to be_nil
  end

  it 'creates a tax in the current organization' do
    expect do
      post admin_taxes_path, params: { tax: attributes }
    end.to change(organization.taxes, :count).by(1)
    expect(response).to have_http_status(:see_other)
    expect(organization.taxes.sole.code).to eq('IMP-000001')
  end

  it 'preserves a historical code when an edit submits another code' do
    tax = organization.taxes.create!(attributes)
    patch admin_tax_path(tax), params: { tax: { name: 'Updated', code: 'replacement' } }
    expect(tax.reload.attributes.slice('name', 'code')).to eq('name' => 'Updated', 'code' => 'IVA16')
  end

  it 'keeps filters available after a literal search returns no matches' do
    organization.taxes.create!(attributes.merge(name: 'IVA general'))
    get admin_taxes_path(search: '%')
    document = Nokogiri::HTML(response.body)
    expect(document.at_css('#tax_search')).to be_present
    expect(document.at_css('.promotion-filter-heading h2').text).to eq(
      I18n.t('admin.catalog_directory.search_filters_title')
    )
    trigger = document.at_css('summary.delta-advanced-filter-trigger[aria-controls="tax-advanced-fields"]')
    expect(trigger.at_css('.products-filters__advanced-symbol svg')).to be_present
    expect(document.at_css('#tax-help-title-filters').text)
      .to eq(I18n.t('admin.catalog_directory.search_filters_title'))
    expect(document.at_css('.promotion-directory-empty[data-directory-state="no_matches"]')).to be_present
    expect(document.at_css('#taxes_per_page')).to be_nil
  end

  it 'does not show another organization tax' do
    tax = create(:organization).taxes.create!(attributes)
    get admin_tax_path(tax)
    expect(response).to have_http_status(:not_found)
  end

  it 'shows required field legend on both editor screens' do
    tax = organization.taxes.create!(attributes)
    [new_admin_tax_path, edit_admin_tax_path(tax)].each do |path|
      get path
      expect(response).to have_http_status(:ok)
      expect(Nokogiri::HTML(response.body).at_css('.catalog-footer .text-rose-600')).to be_present
    end
  end

  it 'labels empty choices and supplies SVG flags to the country picker' do
    country
    get new_admin_tax_path
    document = Nokogiri::HTML(response.body)
    document.css('form select[name^="tax["]').each do |select|
      field = select['name'][/tax\[(\w+)\]/, 1]
      expect(select.at_css('option[value=""]').text).to eq(I18n.t!("admin.taxes.prompts.#{field}"))
      expect(select.css('option[selected]').map { |option| option['value'] } - ['']).to be_empty
    end
    expect(document.at_css('#tax_status[role="switch"][checked]')).to be_present
    flag = document.at_css('[data-country-flags="true"] option[data-country-code="MX"]')
    expect(flag['data-flag-url']).to match(%r{/flags/mx[^/]*\.svg})
  end

  it 'preserves the saved country, type and false values when editing' do
    tax = organization.taxes.create!(attributes.merge(status: false, price_included: false))
    get edit_admin_tax_path(tax)
    document = Nokogiri::HTML(response.body)
    expect(document.at_css('#tax_status[role="switch"]').attribute('checked')).to be_nil
    %i[country_id tax_type price_included].each do |key|
      expect(document.at_css("#tax_#{key} option[selected]")['value']).to eq(tax.public_send(key).to_s)
    end
  end

  it 'places contextual help inside the section headings in new, edit and detail views' do
    tax = organization.taxes.create!(attributes)
    [new_admin_tax_path, edit_admin_tax_path(tax), admin_tax_path(tax)].each do |path|
      get path
      expect(response).to have_http_status(:ok)
      document = Nokogiri::HTML(response.body)
      expect(document.css('.catalog-card-heading > .promotion-help > [data-section-help-trigger]').size).to eq(4)
    end
  end
end
