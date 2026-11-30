# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Admin::Languages', type: :request do
  include Devise::Test::IntegrationHelpers

  let!(:user) { create(:user, status: 'active') }

  before do
    create(:organization_membership, user:)
    role = create(:system_role, :system)
    create(:user_role, user:, system_role: role)
    GranularPermissionCatalog.sync!
    codes = GranularPermissionCatalog::ACTIONS.map { |action| "languages.#{action}" }
    Permission.where(code: codes).find_each do |permission|
      create(:system_role_permission, system_role: role, permission:)
    end
    sign_in user
  end

  after do
    sign_out user
  end

  {
    es: ['Idioma creado correctamente', 'Idioma actualizado correctamente', 'Idioma eliminado correctamente'],
    en: ['Language created successfully', 'Language updated successfully', 'Language deleted successfully'],
    ko: ['언어가 성공적으로 생성되었습니다', '언어가 성공적으로 업데이트되었습니다', '언어가 성공적으로 삭제되었습니다']
  }.each do |locale, messages|
    it "returns localized create, update and delete notices in #{locale}" do
      preference = Language.find_by(code: locale.to_s) || create(:language, code: locale.to_s)
      user.update!(language: preference)
      post admin_languages_path,
           params: { language: { name: 'French draft', code: 'fr', flag_iso: 'fr', status: 'inactive' } }
      expect(flash[:notice]).to eq(messages[0])

      language = Language.find_by!(code: 'fr')
      patch admin_language_path(language), params: { language: { name: 'French revised' } }
      expect(flash[:notice]).to eq(messages[1])

      delete admin_language_path(language)
      expect(flash[:notice]).to eq(messages[2])
    end
  end

  describe 'modal create/edit contracts' do
    let(:frame_headers) { { 'Turbo-Frame' => 'language_modal' } }

    it 'renders new and edit forms within the existing dialog frame' do
      language = create(:language, name: 'French draft', code: 'fr', flag_iso: 'fr', status: 'inactive')

      get new_admin_language_path, headers: frame_headers
      expect(response).to have_http_status(:ok)
      document = Nokogiri::HTML(response.body)
      expect(document.at_css('turbo-frame#language_modal [role="dialog"]')).to be_present
      expect(document.at_css('form[data-turbo-frame="language_modal"]')).to be_present
      expect(document.at_css('[data-modal-dismiss]')).to be_present

      get edit_admin_language_path(language), headers: frame_headers
      expect(response).to have_http_status(:ok)
      document = Nokogiri::HTML(response.body)
      expect(document.at_css('turbo-frame#language_modal [role="dialog"]')).to be_present
      expect(document.at_css('#language_code[readonly]')).to be_present
    end

    it 'preserves validation messages in the frame on an invalid create' do
      post admin_languages_path, headers: frame_headers.merge('Accept' => 'text/vnd.turbo-stream.html'),
                                 params: { language: { name: '', code: '', flag_iso: '' } }

      expect(response).to have_http_status(:unprocessable_content)
      document = Nokogiri::HTML(response.body)
      expect(document.at_css('turbo-frame#language_modal [role="dialog"]')).to be_present
      expect(document.at_css('#language_name_error')).to be_present
    end

    it 'keeps an invalid edit inside the dialog' do
      language = create(:language, name: 'French draft', code: 'fr', flag_iso: 'fr', status: 'inactive')

      patch admin_language_path(language),
            headers: frame_headers.merge('Accept' => 'text/vnd.turbo-stream.html'),
            params: { language: { name: '' } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(response.body).to include('turbo-frame id="language_modal"')
      expect(language.reload.name).to eq('French draft')
    end

    it 'closes the modal through a successful Turbo Stream response' do
      post admin_languages_path,
           headers: frame_headers.merge('Accept' => 'text/vnd.turbo-stream.html'),
           params: { language: { name: 'French draft', code: 'fr', flag_iso: 'fr', status: 'inactive' } }

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('target="language_modal"')
      expect(response.body).to include('target="languages_list"')
      expect(response.body).to include('target="languages-metrics"')
      expect(Language.find_by(code: 'fr')).to be_present
    end
  end

  describe 'GET /admin/languages/new' do
    it 'renders the new language form' do
      get new_admin_language_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('name="language[name]"')
      expect(response.body).not_to include('name="language[status]"')
    end
  end

  describe 'GET /admin/languages/:id' do
    it 'renders an existing language' do
      language = create(:language, name: 'Language details', code: 'ld', flag_iso: 'ld')

      get admin_language_path(language)

      expect(response).to have_http_status(:ok)
      expect(response.body).to include('Language details')
    end
  end

  describe 'POST /admin/languages' do
    it 'sends a "created" notification to the current user' do
      expect do
        post admin_languages_path(format: :turbo_stream),
             params: { language: { name: 'Test Language', code: 'tl', flag_iso: 'tl', status: 'inactive' } }
      end.to change(Noticed::Notification, :count).by(1)

      notification = Noticed::Notification.last
      expect(notification.recipient).to eq(user)
      expect(notification.params[:action]).to eq('created')
    end

    it 'broadcasts the updated catalog to subscribed clients' do
      expect(Turbo::StreamsChannel).to receive(:broadcast_update_to)
        .at_least(:once)
        .with('language_selector', target: 'language_selector_content', html: kind_of(String))

      post admin_languages_path(format: :turbo_stream),
           params: { language: { name: 'Test Language', code: 'tl', flag_iso: 'tl', status: 'inactive' } }
    end

    it 'registers a supported language as inactive when status is omitted' do
      expect do
        post admin_languages_path(format: :turbo_stream),
             params: { language: { name: 'English', code: 'en', flag_iso: 'us' } }
      end.to change(Language, :count).by(1)

      expect(Language.find_by(code: 'en').status).to eq('inactive')
    end

    it 're-renders the form when the language is invalid' do
      post admin_languages_path,
           params: { language: { name: '', code: '', flag_iso: '' } }

      expect(response).to have_http_status(:unprocessable_content)
    end

    it 'restores an archived locale with the same ID and all its translations' do
      language = create(:language, name: 'French draft', code: 'fr', flag_iso: 'fr', status: 'inactive')
      translation = create(:translate, language:, key: 'custom.headline', value: 'Custom wording')
      delete admin_language_path(language, format: :turbo_stream)
      expect(language.reload.deleted_at).to be_present

      post admin_languages_path(format: :turbo_stream),
           params: { language: { name: 'French restored', code: 'FR', flag_iso: 'ca', status: 'inactive' } }

      expect(response).to have_http_status(:ok)
      expect(Language.where(code: 'fr').count).to eq(1)
      expect(language.reload.deleted_at).to be_nil
      expect(language.name).to eq('French restored')
      expect(language.flag_iso).to eq('ca')
      expect(translation.reload.language_id).to eq(language.id)
      expect(translation.value).to eq('Custom wording')
    end

    it 'does not restore an archived locale with invalid form values' do
      archived = create(:language, name: 'French draft', code: 'fr', flag_iso: 'fr', status: 'inactive')
      archived.update!(deleted_at: Time.current)

      post admin_languages_path,
           params: { language: { name: '', code: 'fr', flag_iso: 'fr', status: 'inactive' } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(archived.reload.deleted_at).to be_present
    end

    it 'redirects after an HTML create and sets a notice' do
      post admin_languages_path,
           params: { language: { name: 'HTML Language', code: 'hl', flag_iso: 'hl', status: 'inactive' } }

      expect(response).to redirect_to(admin_languages_path)
      expect(flash[:notice]).to eq(I18n.t('admin.languages.created', raise: true))
    end
  end

  describe 'unsupported and protected language changes' do
    it 'does not allow creating an active language through forged parameters' do
      post admin_languages_path,
           params: { language: { name: 'Français', code: 'fr', flag_iso: 'fr', status: 'active' } }

      expect(response).to have_http_status(:redirect)
      expect(Language.find_by!(code: 'fr')).to be_inactive
    end

    it 'does not allow activating a language through the ordinary edit endpoint' do
      language = create(:language, :english, status: 'inactive')
      patch admin_language_path(language), params: { language: { name: 'English', status: 'active' } }
      expect(response).to have_http_status(:redirect)
      expect(language.reload).to be_inactive
    end

    it 'rejects activation of a language absent from the configured locales' do
      language = create(:language, code: 'fr', flag_iso: 'fr', status: 'inactive')
      patch activate_admin_language_path(language)
      expect(response).to have_http_status(:see_other)
      expect(language.reload).to be_inactive
      expect(flash[:alert]).to be_present
    end

    it 'activates a ready language from its dedicated endpoint' do
      language = create(:language, :english, status: 'inactive')
      patch activate_admin_language_path(language)
      expect(response).to have_http_status(:see_other)
      expect(language.reload).to be_active
      expect(flash[:notice]).to be_present
    end

    it 'reassigns user preferences when deactivating a locale' do
      default = create(:language, code: 'es', name: 'Español', flag_iso: 'mx')
      language = create(:language, :english, status: 'active')
      another = create(:user, language:)
      patch deactivate_admin_language_path(language)
      expect(response).to have_http_status(:see_other)
      expect(language.reload).to be_inactive
      expect(another.reload.language).to eq(default)
    end

    it 'protects the default language against deactivation' do
      language = create(:language, code: 'es', name: 'Español', flag_iso: 'mx')
      patch deactivate_admin_language_path(language)
      expect(response).to have_http_status(:see_other)
      expect(language.reload).to be_active
    end

    it 'rejects a code change from a forged request' do
      language = create(:language, :english)
      patch admin_language_path(language),
            params: { language: { code: 'ko' } }

      expect(response).to have_http_status(:unprocessable_content)
      expect(language.reload.code).to eq('en')
    end

    it 'does not allow removing the default Spanish language' do
      language = create(:language, code: 'es', name: 'Español', flag_iso: 'mx')
      delete admin_language_path(language)

      expect(response).to have_http_status(:see_other)
      expect(language.reload.deleted_at).to be_nil
    end
  end

  describe 'PATCH /admin/languages/:id' do
    let!(:language) { create(:language, name: 'Old Name', code: 'ol', flag_iso: 'ol') }

    it 'sends an "updated" notification to the current user' do
      expect do
        patch admin_language_path(language, format: :turbo_stream),
              params: { language: { name: 'New Name', code: 'ol', flag_iso: 'ol', status: 'inactive' } }
      end.to change(Noticed::Notification, :count).by(1)

      notification = Noticed::Notification.last
      expect(notification.recipient).to eq(user)
      expect(notification.params[:action]).to eq('updated')
    end

    it 'broadcasts the updated catalog to subscribed clients' do
      expect(Turbo::StreamsChannel).to receive(:broadcast_update_to)
        .at_least(:once)
        .with('language_selector', target: 'language_selector_content', html: kind_of(String))

      patch admin_language_path(language, format: :turbo_stream),
            params: { language: { name: 'New Name', code: 'ol', flag_iso: 'ol', status: 'inactive' } }
    end

    it 're-renders the edit form when the update is invalid' do
      patch admin_language_path(language),
            params: { language: { name: '', code: 'ol', flag_iso: 'ol' } }

      expect(response).to have_http_status(:unprocessable_content)
    end

    it 'redirects after an HTML update and sets a notice' do
      patch admin_language_path(language),
            params: { language: { name: 'Updated HTML Language', code: 'ol', flag_iso: 'ol', status: 'inactive' } }

      expect(response).to redirect_to(admin_languages_path)
      expect(flash[:notice]).to eq(I18n.t('admin.languages.updated', raise: true))
    end
  end

  describe 'catalog authorization' do
    it 'forbids language actions for an authenticated user without catalog permission' do
      restricted = create(:user, status: 'active')
      create(:organization_membership, user: restricted)
      sign_out user
      sign_in restricted

      get admin_languages_path
      expect(response).to have_http_status(:forbidden)

      post admin_languages_path,
           params: { language: { name: 'Unauthorized', code: 'zz', flag_iso: 'zz', status: 'inactive' } }
      expect(response).to have_http_status(:forbidden)
      expect(Language.find_by(code: 'zz')).to be_nil

      language = create(:language, code: 'fr', status: 'inactive')
      patch activate_admin_language_path(language)
      expect(response).to have_http_status(:forbidden)
      expect(language.reload).to be_inactive
    end
  end

  describe 'DELETE /admin/languages/:id' do
    let!(:language) { create(:language, name: 'ToDelete', code: 'td', flag_iso: 'td') }

    it 'retains search, status and sorting when a filtered language is deleted' do
      language.update!(status: 'inactive')
      create(:language, name: 'Another language', code: 'ot', flag_iso: 'ot', status: 'inactive')

      delete admin_language_path(language, search: 'ToDelete', status: 'inactive', sort: 'code',
                                           direction: 'desc', per_page: 5, format: :turbo_stream)

      expect(response).to have_http_status(:ok)
      page = Nokogiri::HTML(response.body)
      expect(page.at_css('.languages-active-filters')).to be_present
      expect(page.at_css('.languages-empty')).to be_present
      expect(page.at_css('.languages-name')).to be_nil
      expect(response.body).to include('sort=code')
      expect(language.reload.deleted_at).to be_present
    end

    it 'clamps the page after deleting the sole record on the last page' do
      language.update!(status: 'inactive')
      create_list(:language, [6 - Language.not_deleted.count, 0].max, status: 'inactive')

      delete admin_language_path(language, per_page: 5, page: 2, format: :turbo_stream)

      expect(response).to have_http_status(:ok)
      page = Nokogiri::HTML(response.body)
      expect(page.css('.languages-desktop-table tbody tr').size).to eq(5)
      expect(page.at_css('.languages-page-size')).to be_present
      canonical = page.at_css('.languages-results[data-controller="languages-page-state"]')
      expect(canonical).to be_present
      expect(canonical['data-languages-page-state-url-value']).to include('per_page=5')
      expect(canonical['data-languages-page-state-url-value']).not_to include('page=2')
    end

    it 'sends a "destroyed" notification to the current user' do
      expect do
        delete admin_language_path(language, format: :turbo_stream)
      end.to change(Noticed::Notification, :count).by(1)

      notification = Noticed::Notification.last
      expect(notification.recipient).to eq(user)
      expect(notification.params[:action]).to eq('destroyed')
    end

    it 'stores the actor user in the notification params' do
      delete admin_language_path(language, format: :turbo_stream)

      notification = Noticed::Notification.last
      expect(notification.params[:user]).to eq(user)
    end

    it 'keeps the soft-deleted language record accessible on the notification' do
      delete admin_language_path(language, format: :turbo_stream)

      notification = Noticed::Notification.last
      expect(notification.record).to be_a(Language)
      expect(notification.record.code).to eq('td')
    end

    it 'broadcasts the updated catalog to subscribed clients' do
      expect(Turbo::StreamsChannel).to receive(:broadcast_update_to)
        .at_least(:once)
        .with('language_selector', target: 'language_selector_content', html: kind_of(String))

      delete admin_language_path(language, format: :turbo_stream)
    end

    it 'appears in user.notifications even when the language is soft-deleted' do
      delete admin_language_path(language, format: :turbo_stream)

      notification = user.notifications.find_by(
        noticed_events: { record_type: 'Language', record_id: language.id }
      )
      expect(notification).to be_present
      expect(notification.params[:action]).to eq('destroyed')
    end
  end

  describe 'GET /admin/languages' do
    before do
      create_list(:language, 15)
    end

    it 'returns a paginated list with at least 10 items per page' do
      get admin_languages_path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(I18n.t('admin.languages.index.total_count', count: Language.not_deleted.count))
    end

    it 'respects the per_page query param' do
      get admin_languages_path(per_page: 5)

      expect(response).to have_http_status(:ok)
    end

    it 'shows the total count of languages (not just page count)' do
      get admin_languages_path

      total = Language.not_deleted.count
      expect(response.body).to include(I18n.t('admin.languages.index.total_count', count: total))
    end

    it 'sorts by name in descending order when direction=desc' do
      get admin_languages_path(sort: 'name', direction: 'desc')

      expect(response).to have_http_status(:ok)
    end

    it 'uses full navigation for sorting and pagination to synchronize filter controls' do
      get admin_languages_path(search: 'Language', status: 'inactive', per_page: 5, sort: 'name')

      document = Nokogiri::HTML(response.body)
      sort_link = document.at_css('.languages-desktop-table th:nth-child(2) a')
      page_link = document.at_css('.languages-pagination-links a')

      expect(sort_link['data-turbo-frame']).to eq('_top')
      expect(sort_link['href']).to include('search=Language')
      expect(sort_link['href']).to include('status=inactive')
      expect(page_link['data-turbo-frame']).to eq('_top') if page_link
    end

    it 'keeps the common page-size controls for a small nonempty catalog' do
      create(:language, code: I18n.default_locale.to_s)
      Language.not_deleted.find_each do |language|
        language.update!(deleted_at: Time.current) unless language.code == I18n.default_locale.to_s
      end

      get admin_languages_path

      page = Nokogiri::HTML(response.body)
      expect(page.at_css('.languages-page-size')).to be_present
      expect(page.css('.languages-pagination-arrow[aria-disabled="true"]').size).to eq(2)
    end

    it 'uses stable identifier order for tied statuses across pagination' do
      get admin_languages_path(sort: 'status', direction: 'asc', per_page: 5)

      codes = Nokogiri::HTML(response.body).css('.languages-desktop-table tbody .languages-code')
      actual = codes.map { |element| element.text.strip }
      expected = Language.not_deleted.order(status: :asc, id: :asc).limit(5).pluck(:code)

      expect(actual).to eq(expected)
    end

    it 'keeps the common footer when a large catalog is narrowed to one result' do
      create(:language, code: 'zz', flag_iso: 'zz', name: 'Unique filtered result', status: 'inactive')

      get admin_languages_path(search: 'Unique filtered result', per_page: 5)

      document = Nokogiri::HTML(response.body)
      expect(document.css('.languages-desktop-table tbody tr').size).to eq(1)
      expect(document.at_css('.languages-page-size')).to be_present
      expect(document.at_css('.languages-pagination')).to be_present
    end

    it 'uses distinct IDs for hidden page size and visible page-size selector' do
      get admin_languages_path(per_page: 5)

      document = Nokogiri::HTML(response.body)
      expect(document.css('#languages_per_page').size).to eq(1)
      expect(document.at_css('#languages_filter_per_page')['value']).to eq('5')
      expect(document.at_css('label[for="languages_per_page"]')).to be_present
    end

    it 'exposes a canonical URL for out-of-range page requests' do
      get admin_languages_path(page: 999, per_page: 5)

      document = Nokogiri::HTML(response.body)
      result = document.at_css('.languages-results[data-controller="languages-page-state"]')
      expect(result).to be_present
      expect(result['data-languages-page-state-url-value']).to include('per_page=5')
      expect(result['data-languages-page-state-url-value']).not_to include('page=999')
    end

    it 'sorts by code column' do
      get admin_languages_path(sort: 'code')

      expect(response).to have_http_status(:ok)
    end

    it 'filters by search term' do
      create(:language, name: 'Spanish', code: 'es', flag_iso: 'es')

      get admin_languages_path(search: 'Spanis')

      expect(response).to have_http_status(:ok)
    end

    it 'keeps the common catalog header and New language above filters' do
      get admin_languages_path

      document = Nokogiri::HTML(response.body)
      row = document.at_css('.languages-page-header')
      action = row.at_css('.languages-new-button')
      filters = document.at_css('form.languages-filters')

      expect(row.at_css('.catalog-list-subtitle').text.strip).to eq(I18n.t('admin.languages.index.subtitle'))
      expect(action['data-turbo-frame']).to eq('language_modal')
      expect(filters).to be_present
      expect(document.at_css('.languages-actions-bar')).to be_nil
      expect(document.at_css('.languages-filters .languages-new-button')).to be_nil
      expect(document.css('.languages-new-button').size).to eq(1)
      expect(document.at_css('header.languages-page-header + .languages-metrics')).to be_present
      expect(document.at_css('.languages-metrics + #languages_filters form.languages-filters')).to eq(filters)
    end

    it 'renders compact automatic filters without a wide submit input' do
      get admin_languages_path

      form = Nokogiri::HTML(response.body).at_css('form.languages-filter-form')
      expect(form).to be_present
      expect(form['data-controller']).to eq('languages-search')
      expect(form.at_css('input[type="submit"]')).to be_nil
      expect(form.at_css('input#search')['data-action']).to include('debouncedSubmit')
      expect(form.at_css('select#status')['data-action']).to include('submitNow')
    end

    it 'uses the Promotions action icons and table presentation' do
      language = create(:language, name: 'French draft', code: 'fr', flag_iso: 'fr', status: 'inactive')
      get admin_languages_path(code: language.code)

      document = Nokogiri::HTML(response.body)
      table = document.at_css('table.languages-directory-table')
      expect(table.at_css('caption.sr-only')).to be_present
      row = table.css('tbody tr').find { |item| item.at_css('.languages-code')&.text == language.code }
      expect(row).to be_present
      expect(row.at_css('.languages-name-link')['href']).to eq(admin_language_path(language))
      expect(row.at_css('.languages-status-dot')).to be_present
      expect(row.css('.languages-row-actions .catalog-list-icon-button').size).to eq(3)
      expect(row.css('.languages-row-actions svg').size).to eq(3)
      expect(row.at_css('form[data-turbo-confirm]')).to be_present
      expect(row.at_css('.languages-row-actions a[data-turbo-frame="language_modal"]')).to be_present
    end

    it 'shows a disabled remove action for the protected default language' do
      default_language = create(:language, code: I18n.default_locale.to_s, name: 'Español', flag_iso: 'mx')
      get admin_languages_path

      document = Nokogiri::HTML(response.body)
      row = document.css('.languages-desktop-table tbody tr').find do |item|
        item.at_css('.languages-code')&.text == default_language.code
      end
      expect(row).to be_present
      expect(row.at_css('.languages-icon-button--danger[disabled]')).to be_present
      expect(row.at_css('.languages-row-actions form')).to be_nil
    end

    it 'renders promotion-style metrics, sorting and contextual Deltin help' do
      get admin_languages_path

      document = Nokogiri::HTML(response.body)
      expect(document.css('.languages-metric').size).to eq(4)
      expect(document.at_css('form.languages-directory-sort label[for="languages_sort"]')).to be_present
      expect(document.at_css('select#languages_sort')['data-action']).to include('submitNow')
      expect(document.css('.languages-help').size).to eq(3)
      expect(document.css('.languages-help img[src*="deltin/waving"]').size).to eq(3)
    end

    it 'filters by exact code and default language without losing sort or page size' do
      french = create(:language, name: 'Français draft', code: 'fr', flag_iso: 'fr', status: 'inactive')
      get admin_languages_path(code: 'FR', default_only: 'no', sort: 'updated_at', direction: 'desc', per_page: 5)

      document = Nokogiri::HTML(response.body)
      expect(document.css('.languages-desktop-table tbody tr').size).to eq(1)
      expect(document.at_css('.languages-code').text).to eq(french.code)
      expect(document.css('.languages-filter-chip').size).to eq(2)
      expect(document.at_css('#languages_sort option[selected]')['value']).to eq('updated_at')
      expect(document.at_css('.languages-sort-direction')['href']).to include('per_page=5', 'sort=updated_at')
      expect(document.at_css('#languages-advanced-fields')).to be_present

      get admin_languages_path(default_only: 'yes')
      document = Nokogiri::HTML(response.body)
      expect(document.css('.languages-desktop-table tbody tr').map { |row| row.at_css('.languages-code').text })
        .to all(eq(I18n.default_locale.to_s))
    end

    it 'keeps its empty state while hiding pagination and rows-per-page controls' do
      get admin_languages_path(search: 'no-such-language-match-91828')

      document = Nokogiri::HTML(response.body)
      expect(document.at_css('.languages-empty')).to be_present
      expect(document.at_css('footer.languages-pagination')).to be_nil
      expect(document.at_css('#languages_per_page')).to be_nil
    end

    it 'opens contextual help within the new language form' do
      get new_admin_language_path

      document = Nokogiri::HTML(response.body)
      expect(document.at_css('.languages-editor-help-strip .languages-help')).to be_present
      expect(document.at_css('.languages-editor-help-strip img[src*="deltin/waving"]')).to be_present
    end

    it 'differentiates filtered empty results from an empty catalog' do
      get admin_languages_path(search: 'nothing-matches-this-language')

      expect(response).to have_http_status(:ok)
      expect(response.body).to include(I18n.t('admin.languages.ui.no_results_title'))
      expect(response.body).to include('languages-active-filters')
      expect(response.body).not_to include(I18n.t('admin.languages.index.empty_title'))
    end

    it 'keeps filter parameters in removable chips' do
      get admin_languages_path(search: 'Language', status: 'inactive', sort: 'name')

      page = Nokogiri::HTML(response.body)
      chips = page.css('.languages-filter-chip')
      expect(chips.size).to eq(2)
      expect(chips[0]['href']).to include('status=inactive')
      expect(chips[1]['href']).to include('search=Language')
    end

    it 'filters by status' do
      create(:language, status: 'inactive')

      get admin_languages_path(status: 'inactive')

      expect(response).to have_http_status(:ok)
    end
  end
end
