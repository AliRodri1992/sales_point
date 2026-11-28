# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Products module browser flows', type: :feature, js: true do
  include Warden::Test::Helpers

  let(:organization) { create(:organization) }
  let(:administrator) { create(:user, :english) }

  before do
    create(:organization_membership, organization:, user: administrator)
    create(:user_role, user: administrator,
                       system_role: create(:system_role, :system, code: 'administrator'))
    Warden.test_mode!
    login_as(administrator, scope: :user)
  end

  after { Warden.test_reset! }

  scenario 'selects an unsaved variant and presentation for a new barcode in the same form' do
    visit new_admin_product_path
    fill_in 'product_name', with: 'Single form catalog'
    fill_in 'product_code', with: 'SINGLE-FORM-CATALOG'
    fill_in 'product_price', with: '42'

    click_button 'Add variant'
    within('#product-variants [data-nested-catalog-row]') do
      find('input[name$="[name]"]').set('Large')
      find('input[name$="[sku]"]').set('SINGLE-FORM-LARGE')
    end

    click_button 'Add presentation'
    within('#product-presentations [data-nested-catalog-row]') do
      find('input[name$="[name]"]').set('Box')
      find('input[name$="[units]"]').set('6')
    end

    click_button 'Add another barcode'
    selected_immediately = {}
    within('#product-barcodes [data-nested-catalog-row]') do
      find('input[name$="[value]"]').set('LARGE-BOX-42')
      variant_field = find('select[name$="[product_variant_id]"]', visible: :all)
      variant_select = variant_field.find(:xpath, '..')
      expect(variant_select).to have_css('button[aria-haspopup="listbox"]')
      variant_select.find('button[aria-haspopup="listbox"]').click
      variant_select.find('[role="option"]', text: 'Large', exact_text: true).click
      selected_immediately[:variant] = variant_field.value

      presentation_field = find('select[name$="[product_presentation_id]"]', visible: :all)
      presentation_select = presentation_field.find(:xpath, '..')
      presentation_select.find('button[aria-haspopup="listbox"]').click
      presentation_select.find('[role="option"]', text: 'Box', exact_text: true).click
      selected_immediately[:presentation] = presentation_field.value
      selected_immediately[:variant_after_presentation] = variant_field.value
    end

    # The actual browser form must send the temporary association keys.
    variant_select = find('#product-barcodes select[name$="[product_variant_id]"]', visible: :all)
    presentation_select = find('#product-barcodes select[name$="[product_presentation_id]"]', visible: :all)
    variant_key = find('#product-variants [data-nested-catalog-rows] input[name$="[client_key]"]', visible: :all).value
    presentation_key = find('#product-presentations [data-nested-catalog-rows] input[name$="[client_key]"]',
                            visible: :all).value
    RSpec.configuration.reporter.message(
      "Products browser nested select values: #{selected_immediately.inspect}, " \
      "final_variant=#{variant_select.value.inspect}, final_presentation=#{presentation_select.value.inspect}, " \
      "key_variant=#{variant_key.inspect}, key_presentation=#{presentation_key.inspect}"
    )
    expect(variant_select.value).to eq("new:#{variant_key}")
    expect(presentation_select.value).to eq("new:#{presentation_key}")

    # Editing another field must never clear already-selected temporary options.
    fill_in 'product_description', with: 'Selections survive unrelated typing'
    expect(variant_select.value).to eq("new:#{variant_key}")
    expect(presentation_select.value).to eq("new:#{presentation_key}")

    click_button 'Create product'
    expect(page).to have_current_path(admin_products_path, ignore_query: true)

    product = organization.products.find_by!(code: 'SINGLE-FORM-CATALOG')
    barcode = product.product_barcodes.find_by!(value: 'LARGE-BOX-42')
    expect(barcode.product_variant.name).to eq('Large')
    expect(barcode.product_presentation.name).to eq('Box')
  end

  scenario 'keeps compact advanced filters and explains inverted prices on mobile' do
    page.current_window.resize_to(390, 844)
    visit admin_products_path

    expect(page).to have_css('.products-v9-filter-grid .products-v9-filter-submit')
    find('details.products-filters__advanced summary').click
    fill_in 'products_min_price', with: '200'
    fill_in 'products_max_price', with: '100'
    click_button 'Search'

    expect(page).to have_css('#products_price_range_error', visible: true)
    expect(page).to have_css('#products_min_price[aria-invalid="true"]')
    expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
  end

  scenario 'keeps gallery heights and configuration widths stable at responsive breakpoints' do
    [1440, 1280, 1024, 768, 390].each do |width|
      page.current_window.resize_to(width, 900)
      visit new_admin_product_path
      expect(page).to have_css('.products-e-photo-stage')

      geometry = product_editor_geometry
      expected_height = gallery_height_for(geometry.fetch('viewport'))
      expect(geometry.fetch('photo')).to be_within(1).of(expected_height)
      expect(geometry.fetch('overflow')).to be(false)
      expect(geometry.fetch('help')).to be(true)
      expect(geometry.fetch('pricing')).to eq(geometry.fetch('classification')) if geometry.fetch('viewport') > 1000
      capture_product_editor(width, 'empty')

      click_button 'Add variant'
      click_button 'Add presentation'
      click_button 'Add another barcode'
      expect(page).to have_css('.products-e-inline-row', count: 3)
      expect(product_editor_geometry.fetch('cards')).to eq(geometry.fetch('cards'))
      expect(product_editor_geometry.fetch('overflow')).to be(false)
      capture_product_editor(width, 'populated')

      all('.products-e-inline-remove').reverse_each(&:click)
      expect(page).to have_no_css('.products-e-inline-row')
      expect(product_editor_geometry.fetch('cards')).to eq(geometry.fetch('cards'))
      expect(product_editor_geometry.fetch('overflow')).to be(false)
      capture_product_editor(width, 'removed')
    end
  end

  def gallery_height_for(viewport)
    case viewport
    when 0..420 then 195
    when 421..650 then 215
    when 651..1000 then 245
    else 270
    end
  end

  def product_editor_geometry
    page.evaluate_script(<<~JS)
      (() => {
        const editor = document.querySelector('.products-e-editor');
        const rect = selector => editor.querySelector(selector).getBoundingClientRect();
        const cards = [#{additional_card_geometry}];
        return { viewport: innerWidth, photo: rect('.products-e-photo-stage').height,
          pricing: Math.round(rect('#product-pricing').height),
          classification: Math.round(rect('#product-classification').height),
          cards,
          help: #{section_help_geometry},
          overflow: document.documentElement.scrollWidth > innerWidth ||
            cards.some(card => Math.abs(card[1] - rect('#product-identity').width) > 1)
        };
      })()
    JS
  end

  def additional_card_geometry
    <<~JS.strip
      ...[...editor.querySelectorAll('.products-e-additional')].map(card => {
        const bounds = card.getBoundingClientRect();
        return [Math.round(bounds.x), Math.round(bounds.width)];
      })
    JS
  end

  def section_help_geometry
    <<~JS.strip
      [...editor.querySelectorAll('.products-e-section')].every(card => {
        const bounds = card.getBoundingClientRect();
        const trigger = card.querySelector('[data-section-help-trigger]').getBoundingClientRect();
        return trigger.right <= bounds.right && bounds.right - trigger.right < 25 &&
          trigger.top >= bounds.top && trigger.top - bounds.top < 25;
      })
    JS
  end

  def capture_product_editor(width, state)
    return unless ENV['PRODUCT_VISUAL_EVIDENCE'] == '1'

    directory = Rails.root.join('tmp/product-visual-evidence')
    FileUtils.mkdir_p(directory)
    page.execute_script('window.scrollTo(0, 0)')
    height = page.evaluate_script('document.documentElement.scrollHeight')
    viewport = page.evaluate_script('window.innerWidth')
    screenshot = page.driver.browser.execute_cdp('Page.captureScreenshot', format: 'png',
                                                 captureBeyondViewport: true,
                                                 clip: { x: 0, y: 0, width: viewport, height: height, scale: 1 })
    File.binwrite(directory.join("new-product-#{width}-#{state}.png"), Base64.decode64(screenshot.fetch('data')))
  end
end
