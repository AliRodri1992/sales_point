# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Unified catalog presentation', type: :feature, js: true do
  include Warden::Test::Helpers

  let(:organization) { create(:organization) }

  before do
    administrator = create(:user, :english, system_roles: [create(:system_role, :system, code: 'administrator')])
    create(:organization_membership, organization:, user: administrator)
    create(:category, organization:, name: 'Catalog category')
    create(:product, organization:, name: 'Catalog product')
    create(:unit_of_measure, organization:, name: 'Catalog unit')
    Warden.test_mode!
    login_as(administrator, scope: :user)
  end

  after do
    page.driver.browser.manage.window.resize_to(1400, 900)
    Warden.test_reset!
  end

  scenario 'keeps module titles during Turbo navigation and headings readable at every breakpoint' do
    visit admin_categories_path
    widths = [1440, 768, 390, 320]
    { admin_categories_path => 'Categories', admin_languages_path => 'Languages',
      admin_products_path => 'Products', admin_units_of_measure_path => 'Units of measure' }.each do |path, title|
      page.execute_script('window.Turbo.visit(arguments[0])', path)
      expect(page).to have_title("Delta POS | #{title}", exact: true)
      widths.each do |width|
        page.driver.browser.manage.window.resize_to(width, 900)
        expect(page).to have_css('.catalog-module-heading .catalog-eyebrow', text: 'CATALOGS', exact_text: true)
        expect(page).to have_css('h1.catalog-module-title', text: title, exact_text: true)
        expect(page).to have_css('.catalog-list-directory-heading h2')
        expect(page).to have_css('footer.catalog-list-pagination')
        if width == 1440
          expect(page).to have_css('.catalog-list-desktop-table')
          expect(page).to have_no_css('.catalog-list-mobile-list')
        else
          expect(page).to have_css('.catalog-list-mobile-list .catalog-list-mobile-card')
          expect(page).to have_no_css('.catalog-list-desktop-table')
        end
        layout = page.evaluate_script(<<~JS)
          (() => {
            const heading = document.querySelector('.catalog-module-heading')
            const title = heading.querySelector('h1')
            const box = title.getBoundingClientRect()
            const actions = [...document.querySelectorAll('.catalog-list-icon-button, .catalog-list-pagination-links a')]
              .filter(node => node.getClientRects().length).map(node => node.getBoundingClientRect())
            return {
              eyebrow_before_title: heading.querySelector('.catalog-eyebrow').getBoundingClientRect().bottom <= box.top,
              title_within_viewport: box.left >= 0 && box.right <= innerWidth,
              title_not_clipped: title.scrollWidth <= title.clientWidth,
              touch_targets: actions.every(rect => rect.height >= 44 && rect.width >= 44),
              actions_within_viewport: actions.every(rect => rect.left >= 0 && rect.right <= innerWidth),
              no_horizontal_overflow: document.documentElement.scrollWidth <= innerWidth
            }
          })()
        JS
        expect(layout.values).to all(eq(true)), "#{path} at #{width}px: #{layout.inspect}"
      end
    end
  end

  scenario 'shares the Products advanced filter trigger across the six requested catalogs' do
    create(:language, code: 'fr', name: 'French', flag_iso: 'fr') unless Language.exists?(code: 'fr')
    create(:currency, code: 'MXN') unless Currency.exists?(code: 'MXN')
    organization.promotions.create!(name: 'Shared filter promotion', currency: 'MXN')
    organization.price_lists.create!(name: 'Shared filter price list', currency: 'MXN')

    paths = [admin_products_path, admin_languages_path, admin_categories_path,
             admin_units_of_measure_path, admin_promotions_path, admin_price_lists_path]
    selector = 'details.delta-advanced-filter > summary.delta-advanced-filter-trigger'
    [1440, 390, 320].each do |width|
      page.driver.browser.manage.window.resize_to(width, 900)
      reference = nil
      paths.each do |path|
        visit path
        heading_selector = '.languages-filter-heading h2, .promotion-filter-heading h2, #products-filters-heading'
        expect(page).to have_css(heading_selector,
                                 text: 'Search filters', exact_text: true)
        trigger = find(selector)
        expect(trigger).to have_css('.products-filters__advanced-symbol svg')
        expect(trigger).to have_css('.products-filters__advanced-title', text: 'Advanced filters')
        panel = "##{trigger['aria-controls']}"
        expect(page).to have_no_css(panel, visible: true)
        trigger.send_keys(:enter)
        expect(page).to have_css('details.delta-advanced-filter[open]')
        expect(page).to have_css(panel, visible: true)
        styles = page.evaluate_script(<<~JS)
          (() => {
            const button = document.querySelector('details.delta-advanced-filter > summary.delta-advanced-filter-trigger')
            const style = getComputedStyle(button)
            const icon = button.querySelector('svg')
            const label = button.querySelector('.products-filters__advanced-title')
            return [style.backgroundColor, style.borderTopColor, style.borderRadius,
                    style.color, style.minHeight, getComputedStyle(label).fontSize,
                    getComputedStyle(label).fontWeight, getComputedStyle(icon).width]
          })()
        JS
        reference ||= styles
        expect(styles).to eq(reference), "#{path} at #{width}px: #{styles.inspect} != #{reference.inspect}"
        trigger.send_keys(:enter)
        expect(page).to have_no_css(panel, visible: true)
      end
    end
  end

  scenario 'keeps sorting, page navigation and page size available from the mobile cards' do
    create_list(:product, 11, organization:)
    create_list(:unit_of_measure, 11, organization:)
    create_list(:language, 11)
    page.driver.browser.manage.window.resize_to(390, 1000)

    { 'products' => 'products.name', 'languages' => 'name', 'units_of_measure' => 'name' }.each do |key, sort|
      visit "/admin/#{key}?per_page=5&direction=desc"
      if key == 'languages'
        within('.languages-directory-sort') do
          find("a.languages-sort-direction[href*='direction=asc'][href*='sort=#{sort}']").click
        end
      elsif key == 'products'
        within('.products-directory-sort') do
          find("a.promotion-sort-direction[href*='direction=asc'][href*='sort=#{sort}']").click
        end
      else
        within('.promotion-directory-sort') do
          find("a.promotion-sort-direction[href*='direction=asc'][href*='sort=#{sort}']").click
        end
      end
      expect(page).to have_current_path(/sort=#{Regexp.escape(sort)}/)
      expect(page.current_url).to include('per_page=5', 'direction=asc')
      within('.catalog-list-pagination-links') { click_link '2', exact: true }
      expect(page).to have_current_path(/page=2/)
      expect(page.current_url).to include('per_page=5', "sort=#{sort}")
      page.refresh
      expect(page).to have_css('.catalog-list-pagination [aria-current="page"]', text: '2', exact_text: true)
      wrapper = find("##{key}_per_page", visible: :all).find(:xpath, '..')
      wrapper.find('button[aria-haspopup="listbox"]').click
      wrapper.find('[role="option"]', text: '10', exact_text: true).click
      expect(page).to have_current_path(/per_page=10/)
      expect(page).to have_css('.catalog-list-mobile-card', count: 10)
    end
  end
end
