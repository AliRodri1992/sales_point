# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Catalog headings and browser titles', type: :request do
  let(:organization) { create(:organization) }
  let(:language) { create(:language, :english) }
  let(:administrator) { create(:user, language:) }
  let(:category) { create(:category, organization:) }
  let(:product) { create(:product, organization:) }
  let(:unit_of_measure) { create(:unit_of_measure, organization:) }
  let(:records) do
    { categories: category, languages: language, products: product, units_of_measure: unit_of_measure }
  end

  before do
    create(:organization_membership, organization:, user: administrator, account_status: :active)
    role = create(:system_role, :system, code: 'administrator')
    create(:user_role, user: administrator, organization:, system_role: role)
    sign_in administrator
  end

  def catalog_path(record, action)
    case action
    when :index then polymorphic_path([:admin, record.class])
    when :new then new_polymorphic_path([:admin, record.class])
    when :edit then edit_polymorphic_path([:admin, record])
    when :show then polymorphic_path([:admin, record])
    end
  end

  catalog_records = %i[category language product unit_of_measure].freeze
  catalog_actions = %i[index new edit show].freeze

  {
    'es' => ['Catálogos', 'Categorías', 'Idiomas', 'Productos', 'Unidades de medida'],
    'en' => ['Catalogs', 'Categories', 'Languages', 'Products', 'Units of measure'],
    'ko' => ['카탈로그', '카테고리', '언어', '상품', '측정 단위']
  }.each do |locale, labels|
    context "with the #{locale} locale" do
      let(:language) do
        Language.selectable.find_by(code: locale) ||
          create(:language, code: locale, name: locale, flag_iso: locale, status: :active)
      end

      catalog_records.each_with_index do |record_name, index|
        catalog_actions.each do |action|
          it "keeps the #{locale} #{record_name} module title on #{action}" do
            path = catalog_path(public_send(record_name), action)
            get path

            expect(response).to have_http_status(:ok),
                                "GET #{path} (#{locale}): expected 200, got #{response.status}; " \
                                "Location: #{response.location.inspect}"
            document = Nokogiri::HTML(response.body)
            expect(document.at_css('html')['lang']).to eq(locale)
            expect(document.at_css('head title').text).to eq("Delta POS | #{labels[index + 1]}")

            if action == :index
              expect(document.at_css('.catalog-module-heading .catalog-eyebrow').text.strip).to eq(labels.first)
              expect(document.at_css('.catalog-module-title').text.strip).to eq(labels[index + 1])
              breadcrumb = document.css('nav[aria-label]').find do |nav|
                nav['aria-label'] == I18n.t('admin.breadcrumbs.label', locale:, raise: true)
              end
              expect(breadcrumb).to be_present
              expect(breadcrumb.text).to include(labels[index + 1])
            end
          end
        end
      end
    end
  end

  it 'preserves titles of pages outside these four catalogs' do
    get admin_clients_path
    expect(response).to have_http_status(:ok)
    expect(Nokogiri::HTML(response.body).at_css('head title').text).to eq('Delta POS | Customers')
  end

  it 'shares the category directory structure while retaining each module’s data and actions' do
    records.each do |key, record|
      get polymorphic_path([:admin, record.class])
      document = Nokogiri::HTML(response.body)
      expect(document.at_css('.catalog-list-header .catalog-module-title')).to be_present
      directory = document.at_css('.catalog-list-directory')
      expect(directory).to be_present
      expect(directory.at_css('.catalog-list-directory-heading h2')).to be_present
      expect(directory.at_css('.catalog-list-desktop-table .catalog-list-table')).to be_present
      expect(directory.at_css('.catalog-list-mobile-list .catalog-list-mobile-card')).to be_present
      footer = directory.at_css('footer.catalog-list-pagination')
      expect(footer).to be_present
      expect(footer.at_css('label')['for']).to eq("#{key}_per_page")
      expect(footer.at_css('select')['data-table-page-size-key-value']).to eq(key.to_s)
    end
  end

  it 'keeps collection navigation after a Turbo update replaces the directory' do
    create_list(:category, 6, organization:)
    create_list(:language, 6)
    create_list(:unit_of_measure, 6, organization:)

    records.except(:products).each_value do |record|
      path = polymorphic_path([:admin, record.class])
      patch polymorphic_path([:admin, record], format: :turbo_stream, per_page: 5),
            params: { record.model_name.param_key => { name: 'Updated catalog record' } }
      expect(response).to have_http_status(:ok)
      selectors = '.catalog-list-pagination-links a, .catalog-list-mobile-sort a, .catalog-list-table th a'
      links = Nokogiri::HTML(response.body).css(selectors)
      expect(links).not_to be_empty
      expect(links.map { |link| URI.parse(link['href']).path }.uniq).to eq([path])
    end
  end
end
