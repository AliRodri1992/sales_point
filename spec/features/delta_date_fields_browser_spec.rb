# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Delta date fields', type: :feature, js: true do
  include Warden::Test::Helpers

  let(:organization) { create(:organization) }
  let(:administrator) { create(:user, :english) }

  before do
    create(:organization_membership, organization:, user: administrator)
    create(:user_role, user: administrator, system_role: create(:system_role, :system, code: 'administrator'))
    create(:currency, code: 'MXN')
    Warden.test_mode!
    login_as(administrator, scope: :user)
  end

  after do
    page.current_window.resize_to(1400, 900)
    Warden.test_reset!
  end

  scenario 'uses the shared calendar without time for tax validity dates' do
    visit new_admin_tax_path
    within('.delta-date-field:has(#tax_valid_from)') do
      expect(page).to have_field('tax_valid_from', type: 'date')
      find('.delta-date-open').click
      expect(page).to have_css('.promotion-date-panel:not([hidden])')
      expect(page).to have_no_css('.promotion-date-time', visible: true)
      click_button 'Today'
      click_button 'Apply'
      expect(find('#tax_valid_from').value).to match(/\A\d{4}-\d{2}-\d{2}\z/)
      find('.delta-date-open').click
      click_button 'Clear'
      expect(find('#tax_valid_from').value).to eq('')
    end
  end

  scenario 'keeps the required legend and actions in separate footer groups' do
    visit new_admin_tax_path
    expect(page).to have_css('.delta-required-footer > p')
    expect(page).to have_css('.delta-required-footer-actions', text: 'Cancel')
    page.current_window.resize_to(390, 844)
    expect(page).to have_css('.delta-required-footer > p')
    expect(page).to have_css('.delta-required-footer-actions')
  end

  scenario 'keeps the time picker available for date-time fields' do
    visit new_admin_price_list_path
    within('.delta-date-field:has(#price_list_starts_at)') do
      expect(page).to have_field('price_list_starts_at', type: 'datetime-local')
      find('.delta-date-open').click
      expect(page).to have_css('.promotion-date-time', visible: true)
      find('.promotion-date-time input').set('13:45')
      click_button 'Today'
      click_button 'Apply'
      expect(find('#price_list_starts_at').value).to include('T13:45')
    end
  end
end
