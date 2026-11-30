# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Admin language translations', type: :request do
  include Devise::Test::IntegrationHelpers
  include ActiveJob::TestHelper

  let(:user) { create(:user, status: 'active') }
  let(:language) { create(:language, code: 'es', name: 'Español', flag_iso: 'mx') }
  let(:role) { create(:system_role, :system) }

  before do
    create(:organization_membership, user:)
    create(:user_role, user:, system_role: role)
    GranularPermissionCatalog.sync!
    grant('languages.access')
    sign_in user
  end

  def grant(code)
    create(:system_role_permission, system_role: role, permission: Permission.find_by!(code:))
  end

  it 'requires independent permission for the translation directory and synchronization' do
    get translations_admin_language_path(language)
    expect(response).to have_http_status(:forbidden)

    grant('languages.translations.view')
    post sync_translations_admin_language_path(language)
    expect(response).to have_http_status(:forbidden)

    get translations_admin_language_path(language, search: 'nonexistent-translation-key')
    expect(response).to have_http_status(:ok)
    expect(response.body).not_to include('id="translations_per_page"')
  end

  it 'queues only one synchronization per language' do
    grant('languages.translations.view')
    grant('languages.translations.sync')

    expect do
      post sync_translations_admin_language_path(language)
    end.to have_enqueued_job(TranslationBackupJob)
    expect(response).to have_http_status(:see_other)

    expect do
      post sync_translations_admin_language_path(language)
    end.not_to change(language.translation_backups, :count)
  end

  it 'downloads only a verified backup belonging to the selected language' do
    %w[view history restore].each { |action| grant("languages.translations.#{action}") }
    yaml = YAML.dump('es' => { 'title' => 'Respaldo' })
    backup = language.translation_backups.create!(kind: :sync, status: :completed,
                                                 yaml_content: yaml, checksum: Digest::SHA256.hexdigest(yaml))
    get restore_translation_backup_admin_language_path(language, backup_id: backup.id)
    expect(response).to have_http_status(:ok)
    expect(response.body).to eq(yaml)

    backup.update!(checksum: 'invalid')
    get restore_translation_backup_admin_language_path(language, backup_id: backup.id)
    expect(response).to have_http_status(:unprocessable_content)
  end
end
