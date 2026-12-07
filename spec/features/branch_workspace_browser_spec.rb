# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Branch workspace interactions', type: :feature, js: true do
  include Warden::Test::Helpers

  let(:organization) { create(:organization) }
  let(:administrator) { create(:user, :english) }
  let!(:central) do
    create(:branch, organization:, name: 'Central active', code: 'CENTRAL', contact_email: 'central@example.com')
  end
  let!(:inactive) { create(:branch, organization:, name: 'Central inactive', status: false, code: 'INACTIVE') }
  let!(:north) { create(:branch, organization:, name: 'North office', code: 'NORTH') }

  before do
    create(:organization_membership, user: administrator, organization:)
    create(:user_role, user: administrator, system_role: create(:system_role, :system, code: 'administrator'))
    login_as(administrator, scope: :user)
  end

  after { Warden.test_reset! }

  def branch_browser_state
    { url: page.current_url,
      values: page.evaluate_script('Array.from(new FormData(document.querySelector(".branch-filters")))'),
      logs: page.driver.browser.logs.get(:browser).map(&:message) }.inspect
  end

  def choose_branch_filter(id, label)
    find("##{id}", visible: :all).find(:xpath, '..').find('button[aria-haspopup="listbox"]').click
    find('[role="option"]', text: label, exact_text: true, visible: true).click
  end

  scenario 'filters while typing, retains focus and removes individual badges without a full navigation' do
    visit admin_branches_path
    page.execute_script('window.branchNavigationMarker = "retained"')
    fill_in 'branch-search', with: 'Central'
    expect(page).to have_css('#branch-filter-badges [data-filter-key="search"]')
    within('#branches_list') do
      expect(page).to have_link(central.name, exact: true)
      expect(page).to have_link(inactive.name, exact: true)
      expect(page).to have_no_link(north.name, exact: true)
    end
    expect(page).to have_css('#branch-search:focus')
    choose_branch_filter('branch-filter-status', 'Suspended')
    within('#branches_list') do
      expect(page).to have_link(inactive.name, exact: true)
      expect(page).to have_no_link(central.name, exact: true), -> { branch_browser_state }
    end
    find('#branch-filter-badges [data-filter-key="status"]').click
    expect(page).to have_no_css('#branch-filter-badges [data-filter-key="status"]')
    expect(page).to have_css('#branch-filter-badges [data-filter-key="search"]')
    expect(page).to have_field('branch-search', with: 'Central')
    expect(page).to have_css('#branch-search:focus')
    expect(page.evaluate_script('window.branchNavigationMarker')).to eq('retained')
    find('#branch-filter-badges [data-filter-key="search"]').click
    within('#branches_list') { expect(page).to have_link(north.name, exact: true) }
    expect(page).to have_no_css('#branch-filter-badges [data-filter-key]')
  end

  scenario 'announces updated result counts to assistive technology after filtering' do
    visit admin_branches_path

    results_heading = find('#branches-result-title')
    expect(results_heading.tag_name).to eq('h2')
    expect(results_heading['role']).to be_nil

    announcement = find('#branch-results-announcement', visible: :all)
    expect(announcement['role']).to eq('status')
    expect(announcement['aria-live']).to eq('polite')
    expect(announcement['aria-atomic']).to eq('true')
    expect(announcement.text(:all)).to be_empty

    fill_in 'branch-search', with: 'North'
    within('#branches_list') do
      expect(page).to have_link(north.name, exact: true)
      expect(page).to have_no_link(central.name, exact: true)
    end
    expect(page).to have_css('#branch-results-announcement', text: '1', visible: :all)
    count = find('.branch-results-titlebar .promotion-directory-count')
    expect(count.text).to eq('1')
    expect(find('#branch-results-announcement', visible: :all).text(:all)).to eq(count['aria-label'])
    expect(page).to have_css('#branch-search:focus')
  end

  scenario 'keeps search and pagination context when navigating into a branch and returning' do
    9.times { |n| create(:branch, organization:, name: "Office #{n}") }
    visit admin_branches_path(search: 'Office', per_page: 5)
    within('.branch-pagination') { click_link '2', exact: true }
    expect(page).to have_current_path(admin_branches_path(search: 'Office', per_page: '5', page: '2'),
                                      ignore_query: false)
    expect(page).to have_field('branch-search', with: 'Office')
    within('#branches_list') { click_link 'Office 5', exact: true }
    expect(page).to have_css('h1', text: 'Office 5')
    click_link I18n.t('admin.branches.form.buttons.back', locale: :en), match: :first
    expect(page).to have_field('branch-search', with: 'Office')
    expect(page).to have_css('[aria-current="page"]', text: '2')
  end

  scenario 'retains results during a network error and allows retrying the same search' do
    visit admin_branches_path
    page.execute_script(<<~JS)
      window.originalBranchFetch = window.fetch.bind(window)
      window.fetch = (input, options) => {
        const url = new URL(String(input), window.location.origin)
        if (url.pathname === '/admin/branches' && options?.headers?.Accept?.includes('turbo-stream')) return Promise.reject(new TypeError('Offline'))
        return window.originalBranchFetch(input, options)
      }
    JS
    fill_in 'branch-search', with: 'North'
    expect(page).to have_css('[data-branch-directory-target="error"]', visible: true)
    within('#branches_list') { expect(page).to have_link(central.name, exact: true) }
    page.execute_script('window.fetch = window.originalBranchFetch')
    find('[data-branch-directory-target="error"] button').click
    within('#branches_list') do
      expect(page).to have_link(north.name, exact: true)
      expect(page).to have_no_link(central.name, exact: true), -> { branch_browser_state }
    end
    expect(page).to have_no_css('[data-branch-directory-target="error"]', visible: true)
  end

  scenario 'renders advanced filters and branch forms without mobile overflow and preserves validation values' do
    page.current_window.resize_to(390, 844)
    visit admin_branches_path
    expect(page).to have_css('.promotion-filter-heading h2', text: 'Search filters', exact_text: true)
    expect(page).to have_css('summary.delta-advanced-filter-trigger .products-filters__advanced-symbol svg')
    expect(page).to have_css('#branch-advanced-count[hidden]', visible: :all)
    find('.branch-advanced summary').click
    choose_branch_filter('branch-filter-contact', 'Without email')
    expect(page).to have_css('#branch-filter-badges [data-filter-key="contact"]'), -> { branch_browser_state }
    expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
    [new_admin_branch_path, edit_admin_branch_path(central), admin_branch_path(central)].each do |path|
      visit path
      expect(page).to have_css('main h1', count: 1)
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
    end
    visit edit_admin_branch_path(central)
    expect(find('#branch_code')['readonly']).to be_present
    fill_in 'branch_contact_email', with: 'not-an-email'
    click_button I18n.t('admin.branches.form.buttons.update', locale: :en)
    expect(page).to have_css('[role="alert"]')
    expect(page).to have_field('branch_contact_email', with: 'not-an-email')
    page.current_window.resize_to(1440, 1000)
    visit new_admin_branch_path
  end

  scenario 'creates a branch with operational contact details and country-specific required fields' do
    visit new_admin_branch_path
    fill_in 'branch_name', with: 'Airport office'
    expect(find('#branch_code')['readonly']).to be_present
    fill_in 'branch_contact_email', with: 'airport@example.com'
    fill_in 'branch_notes', with: 'Deliveries at gate two.'
    within('[data-country-flags]') { find('button[aria-haspopup="listbox"]').click }
    find('[role="option"]', text: central.address.country.localized_name, exact_text: true, visible: true).click
    expect(page).to have_css('#branch_address_attributes_exterior_number[aria-required="true"]')
    expect(page).to have_no_css('#branch_address_attributes_exterior_number[required]')
    expect(page).to have_css('form[novalidate]')
    expect(page).to have_css('label[for="branch_name"] .branch-required-mark')
    expect(page).to have_css('[data-country-flags] button[aria-required="true"]')
    fill_in 'branch_address_attributes_street', with: 'Airport avenue'
    fill_in 'branch_address_attributes_exterior_number', with: '20'
    fill_in 'branch_address_attributes_neighborhood', with: 'Centro'
    fill_in 'branch_address_attributes_city', with: 'Ciudad de México'
    fill_in 'branch_address_attributes_state', with: 'CDMX'
    fill_in 'branch_address_attributes_postal_code', with: '01000'
    click_button I18n.t('admin.branches.form.buttons.create', locale: :en)
    expect(page).to have_current_path(admin_branches_path, ignore_query: true)
    record = organization.branches.find_by!(name: 'Airport office')
    expect(record.code).to match(/\ABR-[0-9A-F]{12}\z/)
    expect(record).to have_attributes(contact_email: 'airport@example.com', notes: 'Deliveries at gate two.',
                                      operational_status: 'preparing')
  end

  scenario 'resets dependent location filters when removing a country badge' do
    country = create(:country, name: 'United States', iso_alpha2: 'US', iso_alpha3: 'USA', iso_numeric: '840')
    office = create(:branch, organization:, name: 'Austin office')
    office.address.update!(country:, city: 'Austin', state: 'Texas', postal_code: '78701')
    visit admin_branches_path
    find('.branch-advanced summary').click
    choose_branch_filter('branch-filter-country', country.localized_name)
    expect(page).to have_css('#branch-filter-badges [data-filter-key="country_id"]')
    expect(page.evaluate_script('Array.from(document.querySelector("#branch-filter-state").options).map(o => o.value)'))
      .to contain_exactly('', 'Texas')
    choose_branch_filter('branch-filter-state', 'Texas')
    expect(page).to have_css('#branch-filter-badges [data-filter-key="state"]')
    choose_branch_filter('branch-filter-city', 'Austin')
    expect(page).to have_css('#branch-filter-badges [data-filter-key="city"]')
    find('#branch-filter-badges [data-filter-key="country_id"]').click
    expect(page).to have_no_css('#branch-filter-badges [data-filter-key="country_id"]')
    expect(page).to have_no_css('#branch-filter-badges [data-filter-key="state"]')
    expect(page).to have_no_css('#branch-filter-badges [data-filter-key="city"]')
    within('#branches_list') { expect(page).to have_link(office.name, exact: true) }
  end

  scenario 'hides retired terminals and retains the live register actions' do
    active_register = create(:terminal, branch: central, name: 'Active register', status: 'inactive')
    retired_register = create(:terminal, branch: central, name: 'Retired register', status: 'inactive')
    retired_register.update!(deleted_at: Time.current)

    visit admin_branch_path(central)

    within('#branch-detail-operations') do
      expect(page).to have_text(active_register.name)
      expect(page).to have_no_text(retired_register.name)
      expect(page).to have_button(I18n.t('admin.branch_lifecycle.terminal_actions.active', locale: :en))
    end
  end

  scenario 'supports long operational reasons on a narrow detail screen' do
    page.current_window.resize_to(390, 844)
    visit admin_branch_path(central)

    reason = find('textarea[name="reason"]')
    expect(reason['maxlength']).to eq('2000')
    expect(reason['rows']).to eq('4')
    explanation = 'Temporary closure for maintenance and safety checks. ' * 6
    reason.set(explanation)
    expect(reason.value).to eq(explanation)
    expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
  end

  scenario 'shows branch details without mobile overflow and keeps section navigation usable' do
    page.current_window.resize_to(390, 844)
    visit admin_branch_path(central, search: 'Central', per_page: 5)

    expect(page).to have_css('.branch-detail-header h1', text: central.name)
    expect(page).to have_css('.branch-detail-nav a[href="#branch-detail-lifecycle"]')
    expect(page).to have_css('.branch-detail-nav a[href="#branch-detail-location"]')
    expect(page).to have_css('#branch-detail-location .branch-detail-address-summary')
    expect(page).to have_css('#branch-detail-operations')
    expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)

    within('.branch-detail-nav') { click_link I18n.t('admin.branch_workspace.notes', locale: :en) }
    expect(page).to have_css('#branch-detail-notes:target')
    expect(page.evaluate_script('window.location.hash')).to eq('#branch-detail-notes')
    expect(page).to have_current_path(admin_branch_path(central, search: 'Central', per_page: '5'),
                                      ignore_query: false)
    expect(page).to have_css('#branch-detail-notes')

    within('.branch-detail-actions') { click_link I18n.t('admin.branches.form.buttons.back', locale: :en) }
    expect(page).to have_field('branch-search', with: 'Central')
  end

  scenario 'uses catalog KPIs, sorting and pagination without changing branch filters' do
    visit admin_branches_path

    expect(page).to have_css('.branch-kpi-grid .branch-kpi', count: 5)
    expect(page).to have_css('.promotion-directory-titlebar')
    expect(page).to have_css('.promotion-directory-sort')
    expect(page).to have_css('.branch-pagination .promotion-pagination-arrow')
    expect(page).to have_css('.promotion-directory-filters')
    expect(page).to have_css(".promotion-directory-title > .promotion-help > [aria-controls='branch-help-directory']")
    expect(page).to have_css('.branch-results-titlebar > .promotion-directory-sort')
    find('[data-branch-metric="suspended"]').click
    expect(page).to have_css('[data-branch-metric="suspended"][aria-current="true"]')
    choose_branch_filter('branch_sort', 'Internal code')
    expect(page).to have_current_path(/sort=branches.code/)
    find('.promotion-sort-direction').click
    expect(page).to have_current_path(/direction=desc/)
    fill_in 'branch-search', with: 'No matching branch 00000'
    expect(page).to have_no_css('.promotion-directory-sort')
    expect(page).to have_no_css('.branch-pagination')
    expect(page).to have_css('.promotion-directory-empty')
    expect(page).to have_css(".promotion-directory-title > .promotion-help > [aria-controls='branch-help-directory']")
  end

  scenario 'displays the complete Deltin help on the directory, forms and branch detail' do
    visit admin_branches_path
    %w[overview filters directory].each do |section|
      expect(page).to have_css("[aria-controls='branch-help-#{section}']")
    end
    find("[aria-controls='branch-help-filters']").click
    within('#branch-help-filters') do
      expect(page).to have_css('.languages-help-mascot')
      expect(page).to have_css('.promotion-help-eyebrow')
      expect(page).to have_css('.promotion-help-example')
      find('.promotion-help-close').click
    end
    expect(page).to have_no_css('#branch-help-filters', visible: true)

    sections = %w[identity contact location notes setup retention]
    [new_admin_branch_path, edit_admin_branch_path(central)].each do |path|
      visit path
      sections.each do |section|
        expect(page).to have_css("[aria-controls='branch-help-#{section}']")
      end
    end
    visit admin_branch_path(central)
    %w[lifecycle identity contact location notes].each do |section|
      expect(page).to have_css("[aria-controls='branch-help-#{section}']")
    end
  end

  scenario 'applies postal requirements and restores the address draft when changing country' do
    mexico = central.address.country
    emirates = create(:country, name: 'United Arab Emirates', iso_alpha2: 'AE', iso_alpha3: 'ARE', iso_numeric: '784')
    visit new_admin_branch_path
    choose_branch_filter('branch_address_attributes_country_id', mexico.localized_name)

    expect(page).to have_css('#branch_address_attributes_postal_code[aria-required="true"]')
    expect(page).to have_css('#branch_address_attributes_neighborhood[aria-required="true"]')
    fill_in 'branch_address_attributes_postal_code', with: '54800'
    fill_in 'branch_address_attributes_neighborhood', with: 'Centro'
    choose_branch_filter('branch_address_attributes_country_id', emirates.localized_name)

    expect(page).to have_no_css('#branch_address_attributes_postal_code', visible: true)
    expect(page).to have_no_css('#branch_address_attributes_neighborhood', visible: true)
    expect(page).to have_css('#branch_address_attributes_state[aria-required="false"]')
    expect(page).to have_css('#branch_address_attributes_exterior_number[aria-required="false"]')
    expect(find('#branch_address_attributes_postal_code', visible: :all).value).to eq('')
    choose_branch_filter('branch_address_attributes_country_id', mexico.localized_name)
    expect(page).to have_field('branch_address_attributes_postal_code', with: '54800')
    expect(page).to have_field('branch_address_attributes_neighborhood', with: 'Centro')
  end

  scenario 'suggests Mexican municipality, state and neighborhoods without replacing manual edits' do
    allow(Suppliers::MexicanPostalLookup).to receive(:new).with('54800').and_return(
      instance_double(Suppliers::MexicanPostalLookup, call: {
                        found: true, state: 'Estado de México', municipality: 'Cuautitlán', neighborhoods: ['Centro']
                      })
    )
    visit new_admin_branch_path
    choose_branch_filter('branch_address_attributes_country_id', central.address.country.localized_name)
    fill_in 'branch_address_attributes_city', with: 'Manual municipality'
    fill_in 'branch_address_attributes_postal_code', with: '54800'

    expect(page).to have_field('branch_address_attributes_state', with: 'Estado de México')
    expect(page).to have_field('branch_address_attributes_city', with: 'Manual municipality')
    expect(page).to have_css('[data-supplier-postal-assist-target="choicesWrapper"]', visible: true)
    within('[data-supplier-postal-assist-target="choicesWrapper"]') { find('button[aria-haspopup="listbox"]').click }
    find('[role="option"]', text: 'Centro', exact_text: true, visible: true).click
    expect(page).to have_field('branch_address_attributes_neighborhood', with: 'Centro')
  end
end
