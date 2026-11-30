# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Languages administration quality', type: :feature, js: true do
  include Warden::Test::Helpers

  let(:organization) { create(:organization) }
  let(:administrator) { create(:user, :english, system_roles: [create(:system_role, :system, code: 'administrator')]) }

  before do
    create(:organization_membership, organization:, user: administrator)
    Warden.test_mode!
    login_as(administrator, scope: :user)
  end

  after { Warden.test_reset! }

  scenario 'registers an unsupported language inactive without a status dropdown' do
    visit admin_languages_path
    click_link 'New language'

    fill_in 'language_name', with: 'Français'
    fill_in 'language_code', with: 'fr'
    fill_in 'language_flag_iso', with: 'fr'
    click_button 'Create language'

    expect(page).to have_no_css('#language_modal[aria-hidden="false"]', wait: 10)
    expect(Language.find_by!(code: 'fr')).to be_inactive
  end

  scenario 'updates search and status automatically and clears filters' do
    create(:language, name: 'French draft', code: 'fr', flag_iso: 'fr', status: 'inactive')

    visit admin_languages_path
    expect(page).to have_css('.languages-filter-form[data-controller="languages-search"]')
    expect(page).to have_no_css('.languages-filter-form input[type="submit"]')

    fill_in 'search', with: 'French draft'
    expect(page).to have_css('.languages-filter-chip', text: 'Search: French draft', wait: 10)
    expect(page).to have_css('.languages-name', text: 'French draft')

    within('.languages-filter-status') do
      find('button[aria-haspopup="listbox"]').click
      find('[role="option"]', text: 'Inactive').click
    end

    expect(page).to have_css('.languages-filter-chip', text: 'Status: Inactive', wait: 10)
    click_link 'Clear filters'
    expect(page).to have_no_css('.languages-active-filters', wait: 10)
  end

  scenario 'shows helpful Deltin guidance and preserves advanced code filters' do
    create(:language, name: 'French draft', code: 'fr', flag_iso: 'fr', status: 'inactive')
    visit admin_languages_path

    within '.languages-filter-heading' do
      find('.languages-help button[data-section-help-trigger]').click
    end
    expect(page).to have_css('#languages-help-filters:not([hidden]) img[src*="deltin/waving"]')
    within '#languages-help-filters' do
      find('.promotion-help-close').click
    end
    expect(page).to have_css('#languages-help-filters[hidden]', visible: :all)

    find('.languages-advanced-summary').click
    fill_in 'code', with: 'fr'
    within('.languages-filter-form') { find('.languages-filter-submit').click }
    expect(page).to have_css('.languages-filter-chip', text: 'Code: fr', wait: 10)
    expect(page).to have_css('.languages-name', text: 'French draft')
    expect(page).to have_css('.languages-pagination')
  end

  scenario 'sorts languages and reverses their order on mobile without horizontal overflow' do
    create(:language, name: 'French draft', code: 'fr', flag_iso: 'fr', status: 'inactive')
    page.driver.browser.manage.window.resize_to(390, 844)
    visit admin_languages_path

    within '.languages-directory-sort' do
      find('button[aria-haspopup="listbox"]').click
      find('[role="option"]', text: 'Code', exact_text: true).click
    end
    expect(page).to have_current_path(/sort=code/, wait: 10)

    find('.languages-sort-direction').click
    expect(page).to have_current_path(/direction=desc/, wait: 10)
    expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
  ensure
    page.driver.browser.manage.window.resize_to(1280, 900)
  end

  scenario 'keeps Promotions-style action buttons within responsive language cards' do
    create(:language, name: 'French draft', code: 'fr', flag_iso: 'fr', status: 'inactive')
    page.driver.browser.manage.window.resize_to(900, 844)
    visit admin_languages_path

    expect(page).to have_css('.languages-mobile-list .catalog-list-mobile-card', visible: true)
    expect(page).to have_css('.languages-mobile-list .languages-row-actions .catalog-list-icon-button', visible: true)
    columns = page.evaluate_script(<<~JS)
      getComputedStyle(document.querySelector('.languages-mobile-list')).gridTemplateColumns.trim().split(/\\s+/).length
    JS
    expect(columns).to eq(2)

    page.driver.browser.manage.window.resize_to(390, 844)
    columns = page.evaluate_script(<<~JS)
      getComputedStyle(document.querySelector('.languages-mobile-list')).gridTemplateColumns.trim().split(/\\s+/).length
    JS
    expect(columns).to eq(1)
    expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
  ensure
    page.driver.browser.manage.window.resize_to(1280, 900)
  end

  scenario 'uses readable language cards on narrow screens' do
    create(:language, name: 'French draft', code: 'fr', flag_iso: 'fr', status: 'inactive')
    page.driver.browser.manage.window.resize_to(390, 844)
    visit admin_languages_path

    expect(page).to have_css('.languages-mobile-list', visible: true)
    expect(page).to have_css('.languages-mobile-list .languages-name', text: 'French draft')
    expect(page).to have_no_css('.languages-desktop-table', visible: true)
  ensure
    page.driver.browser.manage.window.resize_to(1280, 900)
  end

  scenario 'creates an inactive language in a centered dialog without an activation dropdown' do
    visit admin_languages_path
    click_link 'New language'

    expect(page).to have_css('#language_modal[aria-hidden="false"] .languages-modal-panel', wait: 10)
    expect(page).to have_css('#language_modal [role="dialog"][aria-modal="true"]')

    within('#language_modal') do
      fill_in 'language_name', with: 'French draft'
      fill_in 'language_code', with: 'fr'
      fill_in 'language_flag_iso', with: 'fr'
      click_button 'Create language'
    end

    expect(page).to have_no_css('#language_modal[aria-hidden="false"]', wait: 10)
    expect(Language.find_by!(code: 'fr')).to be_inactive

    expect(page).to have_no_css('#language_modal[aria-hidden="false"]', wait: 10)
    expect(page).to have_css('.languages-name', text: 'French draft', wait: 10)
    expect(page).to have_current_path(admin_languages_path)
  end

  scenario 'aligns New language with the common catalog heading above filters' do
    page.driver.browser.manage.window.resize_to(1280, 900)
    visit admin_languages_path

    expect(page).to have_css('.languages-page-header .languages-new-button', visible: true)
    expect(page).to have_css('.languages-page-header p', visible: true)
    expect(page).to have_no_css('.languages-actions-bar')
    expect(page).to have_no_css('.languages-filters .languages-new-button')
    positioning = page.evaluate_script(<<~JS)
      (() => {
        const row = document.querySelector('.languages-page-header')
        const description = row.getBoundingClientRect()
        const button = row.querySelector('.languages-new-button').getBoundingClientRect()
        const metrics = document.querySelector('.languages-metrics').getBoundingClientRect()
        const filters = document.querySelector('.languages-filters').getBoundingClientRect()
        return {
          centerDifference: Math.abs((description.top + description.bottom) / 2 - (button.top + button.bottom) / 2),
          gap: metrics.top - description.bottom,
          filterGap: filters.top - metrics.bottom,
          rightGap: Math.abs(button.right - filters.right)
        }
      })()
    JS
    expect(positioning.fetch('centerDifference')).to be <= 4
    expect(positioning.fetch('gap')).to be_between(16, 32)
    expect(positioning.fetch('filterGap')).to be_between(16, 32)
    expect(positioning.fetch('rightGap')).to be <= 2
    within('.languages-page-header') { click_link 'New language' }

    expect(page).to have_css('#language_modal[aria-hidden="false"] .languages-modal-panel', wait: 10)
    dimensions = page.evaluate_script(<<~JS)
      (() => {
        const panel = document.querySelector('.languages-modal-panel')
        const fields = panel.querySelector('.languages-editor__fields')
        return {
          width: Math.round(panel.getBoundingClientRect().width),
          columns: getComputedStyle(fields).gridTemplateColumns.trim().split(/\\s+/).length
        }
      })()
    JS
    expect(dimensions.fetch('width')).to be_between(620, 710)
    expect(dimensions.fetch('columns')).to eq(2)

    page.driver.browser.manage.window.resize_to(390, 844)
    compact = page.evaluate_script(<<~JS)
      (() => {
        const panel = document.querySelector('.languages-modal-panel')
        const rect = panel.getBoundingClientRect()
        return {
          columns: getComputedStyle(panel.querySelector('.languages-editor__fields')).gridTemplateColumns
            .trim().split(/\\s+/).length,
          left: rect.left,
          right: rect.right,
          viewportWidth: window.innerWidth
        }
      })()
    JS
    expect(compact.fetch('columns')).to eq(1)
    expect(compact.fetch('left')).to be >= 0
    expect(compact.fetch('right')).to be <= compact.fetch('viewportWidth')
  ensure
    page.driver.browser.manage.window.resize_to(1280, 900)
  end

  scenario 'edits an existing language without navigating away' do
    create(:language, name: 'French draft', code: 'fr', flag_iso: 'fr', status: 'inactive')
    visit admin_languages_path

    within('.languages-desktop-table tbody tr', text: 'French draft') do
      find('a[data-turbo-frame="language_modal"]', match: :first).click
    end

    expect(page).to have_css('#language_modal[aria-hidden="false"]', wait: 10)
    within('#language_modal') do
      expect(page).to have_css('#language_code[readonly]')
      fill_in 'language_name', with: 'French revised'
      click_button 'Update language'
    end

    expect(page).to have_no_css('#language_modal[aria-hidden="false"]', wait: 10)
    expect(page).to have_css('.languages-name', text: 'French revised', wait: 10)
    expect(page).to have_current_path(admin_languages_path)
  end

  scenario 'confirms activation of a ready language from its details page' do
    language = create(:language, code: 'ko', name: 'Korean', flag_iso: 'kr', status: 'inactive')
    visit admin_language_path(language)

    expect(page).to have_button('Activate language')
    click_button 'Activate language'
    find('.delta-confirm-accept', wait: 10).click

    expect(page).to have_button('Deactivate language', wait: 10)
    expect(language.reload).to be_active
  end

  scenario 'closes the form using Escape without leaving the listing' do
    visit admin_languages_path
    click_link 'New language'
    expect(page).to have_css('#language_modal[aria-hidden="false"]', wait: 10)

    find('#language_modal input#language_name').send_keys(:escape)

    expect(page).to have_no_css('#language_modal[aria-hidden="false"]', wait: 10)
    expect(page).to have_current_path(admin_languages_path)
  end

  scenario 'preserves the current filters after deleting a language' do
    create(:language, name: 'French draft', code: 'fr', flag_iso: 'fr', status: 'inactive')
    visit admin_languages_path(search: 'French', status: 'inactive')

    expect(page).to have_css('.languages-name', text: 'French draft')
    within('.languages-desktop-table tbody tr', text: 'French draft') do
      find('button.languages-icon-button--danger').click
    end
    find('.delta-confirm-accept', wait: 10).click

    expect(page).to have_css('.languages-active-filters', wait: 10)
    expect(page).to have_no_css('.languages-name', text: 'French draft', wait: 10)
    expect(page).to have_field('search', with: 'French')
    expect(find('#status', visible: :all).value).to eq('inactive')
  end

  scenario 'updates the address bar after deleting the final language on page two' do
    create_list(:language, [6 - Language.not_deleted.count, 0].max, status: 'inactive')
    visit admin_languages_path(per_page: 5, page: 2, sort: 'code')

    expect(page).to have_css('.languages-desktop-table tbody tr', count: 1)
    within('.languages-desktop-table tbody tr') { find('button.languages-icon-button--danger').click }
    find('.delta-confirm-accept', wait: 10).click

    expect(page).to have_css('.languages-desktop-table tbody tr', count: 5, wait: 10)
    expect(URI.parse(current_url).query).to include('per_page=5')
    expect(URI.parse(current_url).query).not_to include('page=2')
  end

  scenario 'keeps search and status in sync after sorting and browser back navigation' do
    create(:language, name: 'French draft', code: 'fr', flag_iso: 'fr', status: 'inactive')
    visit admin_languages_path(search: 'French', status: 'inactive')
    expect(page).to have_css('.languages-name', text: 'French draft')

    find('.languages-desktop-table th:nth-child(2) a').click
    expect(page).to have_field('search', with: 'French')
    expect(find('#status', visible: :all).value).to eq('inactive')
    expect(find('input[name="sort"]', visible: :all).value).to eq('code')
    expect(URI.parse(current_url).query).to include('sort=code')

    page.go_back
    expect(page).to have_field('search', with: 'French')
    expect(page).to have_css('.languages-name', text: 'French draft')
  end

  scenario 'does not steal focus on Escape when closed and restores it after Cancel' do
    visit admin_languages_path
    search = find('#search')
    search.click
    search.send_keys(:escape)
    expect(page.evaluate_script('document.activeElement.id')).to eq('search')

    create_button = find('.languages-new-button')
    create_button.click
    expect(page).to have_css('#language_modal[aria-hidden="false"]', wait: 10)
    within('#language_modal') { click_button 'Cancel' }
    expect(page).to have_no_css('#language_modal[aria-hidden="false"]', wait: 10)
    expect(page.evaluate_script('document.activeElement.classList.contains("languages-new-button")')).to be(true)
  end

  scenario 'keeps the language editor inside the viewport across responsive widths' do
    [320, 768, 1440].each do |width|
      page.driver.browser.manage.window.resize_to(width, 900)
      visit admin_languages_path
      click_link 'New language'
      expect(page).to have_css('#language_modal[aria-hidden="false"]', wait: 10)

      bounds = page.evaluate_script(<<~JS)
        (() => {
          const panel = document.querySelector('.languages-modal-panel').getBoundingClientRect()
          return {
            left: panel.left,
            right: panel.right,
            width: window.innerWidth
          }
        })()
      JS
      expect(bounds.fetch('left')).to be >= 0
      expect(bounds.fetch('right')).to be <= bounds.fetch('width')
      within('#language_modal') { click_button 'Cancel' }
    end
  ensure
    page.driver.browser.manage.window.resize_to(1280, 900)
  end

  scenario 'protects persisted identifiers and displays a read-only status' do
    visit edit_admin_language_path(administrator.language)

    expect(page).to have_css('#language_code[readonly]')
    expect(page).to have_no_css('.languages-editor [data-controller="delta-select"]')
    expect(page).to have_css('#language_status[role="status"]')
    expect(page).to have_no_css('select#language_status')
  end

  scenario 'uses the catalog design and responsive translation cards' do
    language = Language.find_by(code: 'en') || create(:language, :english)
    page.driver.browser.manage.window.resize_to(1440, 900)
    visit translations_admin_language_path(language)

    expect(page).to have_css('.translations-workspace.languages-directory-workspace')
    expect(page).to have_css('.translations-values-table', visible: true)
    expect(page).to have_css('.translations-metric', count: 6)
    display = page.evaluate_script("getComputedStyle(document.querySelector('.translations-workspace')).display")
    expect(display).to eq('grid')
    padding = page.evaluate_script("getComputedStyle(document.querySelector('.translations-filters')).paddingTop")
    expect(padding).not_to eq('0px')

    [768, 390, 320].each do |width|
      page.driver.browser.manage.window.resize_to(width, 900)
      expect(page).to have_css('.translations-mobile-card', visible: true)
      expect(page).to have_no_css('.translations-values-table', visible: true)
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
    end
  ensure
    page.driver.browser.manage.window.resize_to(1280, 900)
  end
end
