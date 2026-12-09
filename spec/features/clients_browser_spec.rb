# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Clients directory UX', type: :feature, js: true do
  include Warden::Test::Helpers

  let(:organization) { create(:organization) }
  let(:administrator) { create(:user, :english, system_roles: [create(:system_role, :system, code: 'administrator')]) }

  before do
    create(:organization_membership, user: administrator, organization:)
    Warden.test_mode!
    login_as(administrator, scope: :user)
    page.driver.browser.manage.window.resize_to(1440, 900)
  end

  after do
    page.driver.browser.manage.window.resize_to(1400, 900)
    Warden.test_reset!
  end

  scenario 'shows field-level errors and creates a client from the structured form' do
    create(:client, organization:, name: 'Existing customer')
    visit admin_clients_path
    expect(page).to have_css('#clients-search')
    expect(page).to have_css('#clients-credit', visible: :all)
    find('main > header a', text: 'New customer').click
    expect(page).to have_css('#client-identity-heading')
    expect(page).to have_css('#client-fiscal-heading')

    fill_in 'client_code', with: 'WEB-NEW'
    click_button 'Create customer'
    expect(page).to have_css('#client_name_error', wait: 10)
    expect(page).to have_css('#client_name[aria-invalid="true"]')
    expect(page).to have_field('client_code', with: 'WEB-NEW')

    fill_in 'client_name', with: 'Browser customer'
    fill_in 'client_notes', with: 'Browser note'
    click_button 'Create customer'
    expect(page).to have_current_path(admin_clients_path, wait: 10)
    expect(page).to have_css('tbody', text: 'Browser customer')
    expect(Client.find_by!(code: 'WEB-NEW').notes).to eq('Browser note')
  end

  scenario 'keeps the new, edit and detail screens within mobile and desktop widths' do
    client = create(:client, organization:, name: 'Responsive customer')
    [320, 390, 768, 1440].each do |width|
      page.driver.browser.manage.window.resize_to(width, 900)
      [new_admin_client_path, edit_admin_client_path(client), admin_client_path(client)].each do |path|
        visit path
        expect(page).to have_css('main h1')
        expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
      end
    end
  end

  scenario 'keeps filters accessible and the directory in a scroll container on mobile' do
    page.driver.browser.manage.window.resize_to(390, 844)
    create(:client, organization:, name: 'Mobile client')
    visit admin_clients_path
    expect(page).to have_css('main h1', text: 'Customers')
    expect(page).to have_css('#clients-search')
    expect(page).to have_css('.overflow-x-auto table', text: 'Mobile client')
    expect(page).to have_css('main > header a', text: 'New customer')
  end

  scenario 'shares promotion controls and preserves filters when sorting' do
    create(:client, organization:, name: 'Credit customer', credit_limit: 100)
    visit admin_clients_path(credit: 'yes')
    expect(page).to have_css('.promotion-directory-workspace .promotion-directory-filters')
    expect(page).to have_css('#clients-advanced-fields', visible: true)
    expect(page).to have_css('.promotion-advanced-count', text: '1')
    expect(page).to have_css('.promotion-pagination-arrow', count: 2)
    find("[aria-controls='clients-help-filters']").click
    expect(page).to have_css('#clients-help-filters .languages-help-mascot', visible: true)
    find('#clients-help-filters .promotion-help-close').click
    dropdown = find('#clients_directory_sort', visible: :all).find(:xpath, '..')
    dropdown.find('button[aria-haspopup="listbox"]').click
    dropdown.find('[role="option"]', text: 'Code', exact_text: true).click
    expect(page).to have_current_path(/sort=code/)
    find('.promotion-sort-direction').click
    expect(page).to have_current_path(/direction=desc/)
    expect(URI.parse(current_url).query).to include('credit=yes')
    expect(page).to have_css('#clients-active-filters')
  end

  scenario 'keeps the registered-clients Deltin helper beside its heading on mobile and desktop' do
    create(:client, organization:, name: 'Help placement client')

    [1440, 390, 320].each do |width|
      page.driver.browser.manage.window.resize_to(width, 900)
      visit admin_clients_path
      expect(page).to have_css('.promotion-directory-title #clients-directory-title')
      expect(page).to have_css('.promotion-directory-title [aria-controls="clients-help-directory"]', count: 1)
      expect(page).to have_css('.promotion-directory-titlebar .promotion-directory-sort')
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
    end
    find('.promotion-directory-title [aria-controls="clients-help-directory"]').click
    expect(page).to have_css('#clients-help-directory .languages-help-mascot', visible: true)
  end

  scenario 'keeps recovery filters only when an existing catalogue has no matches' do
    visit admin_clients_path
    expect(page).to have_no_css('#clients-filter-form')
    expect(page).to have_no_css('.promotion-directory-sort')
    expect(page).to have_no_css('#clients_per_page', visible: :all)

    create(:client, organization:, name: 'Existing customer')
    visit admin_clients_path(search: 'unmatched customer 000')
    expect(page).to have_css('#clients-filter-form')
    expect(page).to have_no_css('.promotion-directory-sort')
    expect(page).to have_no_css('#clients_per_page', visible: :all)
    expect(page).to have_css('.promotion-directory-empty')
  end
end
