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

  scenario 'scans with Enter and applies only selected external fields before saving' do
    code = '0012345678905'
    allow(Products::OpenFoodFacts).to receive(:call).with(code, locale: :en).and_return(
      state: 'suggestions', fields: { name: 'External name', brand: 'Grower', package_content: '600 ml' }
    )
    visit admin_products_path
    click_link 'Scan barcode'
    fill_in 'product_name', with: 'My product'
    fill_in 'product_code', with: 'MY-FOOD'
    fill_in 'product_price', with: '18'
    fill_in 'product_barcode', with: code
    find('#product_barcode').send_keys(:enter)
    click_button 'Look up on Open Food Facts'
    within('[data-product-scan-target="preview"]') do
      find('[data-suggestion="brand"] input').set(true)
      find('[data-suggestion="package_content"] input').set(true)
      click_button 'Apply selection'
    end
    expect(page).to have_field('product_name', with: 'My product')
    expect(page).to have_field('product_brand', with: 'Grower')
    find('button[type=submit][data-product-upload-target]').click
    expect(page).to have_current_path(admin_products_path)
    product = organization.products.find_by!(barcode: code)
    expect(product).to have_attributes(name: 'My product', brand: 'Grower', package_content: '600 ml',
                                       open_food_facts_code: code)
    expect(product.product_presentations).to be_empty
  end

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
    create(:product, organization:)
    page.current_window.resize_to(390, 844)
    visit admin_products_path

    expect(page).to have_css('.products-v9-filter-grid .products-v9-filter-submit')
    find('details.products-filters__advanced summary').click
    fill_in 'products_min_price', with: '200'
    fill_in 'products_max_price', with: '100'
    within('.products-v9-filters') { click_button 'Filter' }

    expect(page).to have_css('#products_price_range_error', visible: true)
    expect(page).to have_css('#products_min_price[aria-invalid="true"]')
    expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
  end

  scenario 'opens all eight Deltin helpers by keyboard and returns focus on Escape' do
    visit new_admin_product_path
    triggers = all('[data-section-help-trigger]', count: 8)
    triggers.each do |trigger|
      trigger.send_keys(:enter)
      panel = find_by_id(trigger['aria-controls'])
      expect(panel).to have_css('img.products-e-help-avatar')
      expect(trigger['aria-expanded']).to eq('true')
      trigger.send_keys(:escape)
      expect(panel).not_to be_visible
      expect(page.driver.browser.switch_to.active_element).to eq(trigger.native)
    end
  end

  scenario 'previews, removes, replaces and persists a selected product photo' do
    visit new_admin_product_path
    image_directory = Rails.root.join('app/assets/images')
    attach_file('product-photo-picker', image_directory.join('favicon-32x32.png'), make_visible: true)
    expect(page).to have_text(I18n.t('admin.catalog_design.image_ready', locale: :en))
    expect(page).to have_css('.products-e-photo-stage img[alt="favicon-32x32.png"]')
    find('.products-e-upload-remove').click
    expect(page).to have_css('.products-e-photo-placeholder')
    attach_file('product-photo-picker', image_directory.join('favicon-32x32.png'), make_visible: true)
    expect(page).to have_text(I18n.t('admin.catalog_design.image_ready', locale: :en))
    attach_file('product-photo-picker', image_directory.join('android-chrome-512x512.png'), make_visible: true)
    expect(page).to have_css('.products-e-photo-stage img[alt="android-chrome-512x512.png"]')
    expect(page).to have_text(I18n.t('admin.catalog_design.image_ready', locale: :en))
    fill_in 'product_name', with: 'Photo verification'
    fill_in 'product_code', with: 'PHOTO-VERIFY'
    fill_in 'product_price', with: '15'
    click_button 'Create product'
    expect(page).to have_current_path(admin_products_path, ignore_query: true)
    product = organization.products.find_by!(code: 'PHOTO-VERIFY')
    expect(product.image.filename.to_s).to eq('android-chrome-512x512.png')
    visit edit_admin_product_path(product)
    expect(page).to have_css('.products-e-photo-stage img[alt="Photo verification"]')
  end

  scenario 'validates dropped file type and size before previewing a valid PNG' do
    visit new_admin_product_path
    [['text/plain', 10], ['image/png', (5 * 1024 * 1024) + 1]].each do |mime, bytes|
      drop_product_file(mime, bytes)
      expect(page).to have_text(I18n.t('admin.catalog_design.image_upload_error', locale: :en))
      expect(page).to have_css('.products-e-photo-placeholder')
    end
    drop_product_file('image/png', 0)
    expect(page).to have_text(I18n.t('admin.catalog_design.image_ready', locale: :en))
    expect(page).to have_css('.products-e-photo-stage img[alt="dropped.png"]')
  end

  def drop_product_file(mime, size)
    page.driver.browser.execute_async_script(<<~JS, mime, size)
      const [mime, size, done] = arguments;
      const canvas = document.createElement('canvas');
      canvas.toBlob(png => {
        const file = new File([size ? new Uint8Array(size) : png], 'dropped.png', {type: mime});
        const dataTransfer = new DataTransfer();
        dataTransfer.items.add(file);
        document.querySelector('.products-e-upload-area').dispatchEvent(new DragEvent('drop', {dataTransfer}));
        done();
      }, 'image/png');
    JS
  end

  [[1920, 1080], [1440, 900], [1280, 800], [1024, 768], [768, 1024], [390, 844], [320, 568]].each do |width, height|
    scenario "preserves the product editor geometry at #{width}x#{height}" do
      product = create(:product, organization:)
      page.driver.browser.execute_cdp(
        'Emulation.setDeviceMetricsOverride', width: width, height: height, deviceScaleFactor: 1, mobile: false
      )
      begin
        { new: new_admin_product_path, edit: edit_admin_product_path(product) }.each do |mode, path|
          visit path
          expect(page).to have_css('.products-e-photo-stage')
          baseline = product_editor_geometry
          expect(baseline.values_at('viewport', 'viewportHeight')).to eq([width, height])
          expect(baseline.fetch('photo')).to be_within(1).of(gallery_height_for(width))
          # Measure from the outer border, one pixel beyond the CSS positioning box.
          expected_help = width <= 650 ? [12, 11, 36, 36] : [15, 18, 36, 36]
          expect(baseline.fetch('help')).to eq(Array.new(8, expected_help))
          expect(baseline.fetch('pricing_group_width')).to be_within(1).of(baseline.fetch('cards').first[1])
          expect(baseline.fetch('pricing')).to eq(baseline.fetch('classification')) if width > 1000
          check_product_editor_state(mode, width, 'initial', baseline)
          3.times do |index|
            click_button 'Add variant'
            click_button 'Add presentation'
            click_button 'Add another barcode'
            expect(page).to have_css('.products-e-inline-row', count: (index + 1) * 3)
            check_product_editor_state(mode, width, "rows-#{index + 1}", baseline) unless index == 1
          end
          all('.products-e-inline-remove').reverse_each(&:click)
          expect(page).to have_no_css('.products-e-inline-row')
          check_product_editor_state(mode, width, 'removed', baseline)
          fill_in 'product_name', with: ''
          find('.products-e-editor button[type="submit"]').click
          expect(page).to have_css('#product_name[aria-invalid="true"]')
          check_product_editor_state(mode, width, 'invalid', baseline)
          capture_reference_editor(mode, width) if ENV['PRODUCT_VISUAL_EVIDENCE'] == '1'
        end
      ensure
        page.driver.browser.execute_cdp('Emulation.clearDeviceMetricsOverride')
      end
    end
  end

  def check_product_editor_state(mode, width, state, baseline)
    geometry = product_editor_geometry
    expect(geometry.fetch('cards')).to eq(baseline.fetch('cards'))
    expect(geometry.fetch('overflow')).to be(false)
    return unless ENV['PRODUCT_VISUAL_EVIDENCE'] == '1'

    RSpec.configuration.reporter.message("Editor geometry #{mode}/#{width}/#{state} #{geometry.to_json}")
    capture_product_editor("#{mode}-product-#{width}-#{state}")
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
        const editor = document.querySelector('.products-e-editor'), cards = [#{additional_card_geometry}];
        const rect = selector => editor.querySelector(selector).getBoundingClientRect();
        return { viewport: innerWidth, viewportHeight: innerHeight, photo: rect('.products-e-photo-stage').height,
          pricing_group_width: rect('.products-e-twins').width,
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
      [...editor.querySelectorAll('.products-e-section')].map(card => {
        const bounds = card.getBoundingClientRect();
        const trigger = card.querySelector('[data-section-help-trigger]').getBoundingClientRect();
        return [trigger.top - bounds.top, bounds.right - trigger.right, trigger.width, trigger.height].map(Math.round);
      })
    JS
  end

  def capture_reference_editor(mode, width)
    reference = Rails.root.join('tmp/product-editor-reference/index.html')
    route = mode == :new ? 'nuevo' : 'editar/1'
    page.driver.browser.navigate.to("file://#{reference}##{route}")
    expect(page).to have_css('#product-form .product-photo-stage')
    capture_product_editor("#{mode}-product-#{width}-reference")
  end

  def capture_editor_metrics(directory, name)
    script = Rails.root.join('script/visual/editor_metrics.js').read
    File.write(directory.join("#{name}.json"), JSON.pretty_generate(page.evaluate_script(script)))
  end

  def capture_product_editor(name)
    directory = Rails.root.join('tmp/product-visual-evidence')
    FileUtils.mkdir_p(directory)
    page.execute_script('window.scrollTo(0, 0)')
    capture_editor_metrics(directory, name) if name.end_with?('-initial', '-reference')
    viewport = page.evaluate_script('window.innerWidth')
    screenshot = page.driver.browser.execute_cdp(
      'Page.captureScreenshot',
      format: 'png',
      captureBeyondViewport: true,
      clip: { x: 0, y: 0, width: viewport,
              height: page.evaluate_script('document.documentElement.scrollHeight'), scale: 1 }
    )
    File.binwrite(directory.join("#{name}.png"), Base64.decode64(screenshot.fetch('data')))
  end
end
