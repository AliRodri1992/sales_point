require 'rails_helper'

RSpec.describe Language, type: :model do
  describe 'validations' do
    it 'is valid with valid attributes' do
      language = build(:language)
      expect(language).to be_valid
    end

    it 'requires a name' do
      language = build(:language, name: nil)
      expect(language).not_to be_valid
      expect(language.errors[:name]).to include("can't be blank")
    end

    it 'requires a code' do
      language = build(:language, code: nil)
      expect(language).not_to be_valid
      expect(language.errors[:code]).to include("can't be blank")
    end

    it 'shows only the required error for an empty code' do
      ['', '  ', nil].each do |value|
        language = build(:language, code: value)
        expect(language).not_to be_valid
        expect(language.errors.details[:code].pluck(:error)).to eq([:blank])
      end
    end

    it 'shows only the required error for an empty flag code' do
      ['', '  ', nil].each do |value|
        language = build(:language, flag_iso: value)
        expect(language).not_to be_valid
        expect(language.errors.details[:flag_iso].pluck(:error)).to eq([:blank])
      end
    end

    it 'requires a unique code' do
      create(:language, code: 'en')
      language = build(:language, code: 'en')
      expect(language).not_to be_valid
      expect(language.errors[:code]).to include('has already been taken')
    end

    it 'requires code to be at most 2 characters' do
      language = build(:language, code: 'eng')
      expect(language).not_to be_valid
      expect(language.errors[:code]).to include('is too long (maximum 2 characters)')
    end

    it 'requires flag_iso to be exactly 2 characters' do
      language = build(:language, flag_iso: 'usa')
      expect(language).not_to be_valid
      expect(language.errors[:flag_iso]).to include('has an incorrect length')
    end

    it 'accepts a 2-character code and flag_iso' do
      language = build(:language, code: 'es', flag_iso: 'mx')
      expect(language).to be_valid
    end

    it 'requires a flag_iso' do
      language = build(:language, flag_iso: nil)
      expect(language).not_to be_valid
      expect(language.errors[:flag_iso]).to include("can't be blank")
    end
  end

  describe 'defaults' do
    it 'defaults new non-default records to inactive status' do
      language = Language.new(name: 'Test', code: 'tt', flag_iso: 'tt')
      expect(language.status).to eq('inactive')
    end

    it 'defaults the configured default locale to active' do
      language = Language.new(name: 'Español', code: I18n.default_locale.to_s, flag_iso: 'mx')
      expect(language.status).to eq('active')
    end

    it 'does not override an explicitly set status' do
      language = Language.new(name: 'Test', code: 'tt', flag_iso: 'tt', status: 'inactive')
      expect(language.status).to eq('inactive')
    end
  end

  describe 'supported locales and lifecycle protections' do
    it 'rejects activation of a locale without configured translations' do
      language = build(:language, code: 'fr', status: 'active')
      expect(language).not_to be_valid
      expect(language.errors[:code]).to be_present
    end

    it 'allows registering an unsupported locale as inactive' do
      expect(build(:language, code: 'fr', status: 'inactive')).to be_valid
    end

    it 'does not allow changes to the language identifier' do
      language = create(:language, :english)
      language.code = 'es'

      expect(language).not_to be_valid
      expect(language.errors[:code]).to be_present
    end

    it 'keeps the default locale active and not deleted' do
      language = create(:language, code: 'es', name: 'Español', flag_iso: 'mx')
      language.status = 'inactive'
      expect(language).not_to be_valid
      expect(language.errors[:base]).to be_present

      language.status = 'active'
      language.deleted_at = Time.current
      expect(language).not_to be_valid
    end
  end

  describe 'activation lifecycle' do
    it 'reports an unsupported locale as not ready' do
      language = build(:language, code: 'fr', status: 'inactive')
      expect(language.activation_blockers).to include(:unsupported_locale)
      expect(language.activate_if_ready).to be(false)
      expect(language).to be_inactive
    end

    it 'rejects activation when essential translations are missing' do
      language = build(:language, :english, status: 'inactive')
      allow(I18n).to receive(:exists?).and_return(false)
      expect(language.activation_blockers).to eq([:missing_translations])
      expect(language.activate_if_ready).to be(false)
    end

    it 'activates a configured language with essential translations' do
      language = create(:language, :english, status: 'inactive')
      expect(language.activate_if_ready).to be(true)
      expect(language.reload).to be_active
    end

    it 'reassigns users to the default language on deactivation' do
      default = create(:language, code: I18n.default_locale.to_s, name: 'Español', flag_iso: 'mx')
      english = create(:language, :english, status: 'active')
      user = create(:user, language: english)

      expect(english.deactivate_and_reassign_users).to be(true)
      expect(english.reload).to be_inactive
      expect(user.reload.language).to eq(default)
    end

    it 'never deactivates the configured default language' do
      language = create(:language, code: I18n.default_locale.to_s, name: 'Español', flag_iso: 'mx')
      expect(language.deactivate_and_reassign_users).to be(false)
      expect(language.reload).to be_active
    end
  end

  describe '.restore_retired' do
    it 'keeps the original language and translation identifiers' do
      archived = create(:language, name: 'French draft', code: 'fr', flag_iso: 'fr', status: 'inactive')
      translation = create(:translate, language: archived, key: 'custom.welcome', value: 'Bonjour')
      archived.update!(deleted_at: Time.current)
      candidate = build(:language, name: 'French restored', code: 'fr', flag_iso: 'ca', status: 'inactive')

      restored = described_class.restore_retired(candidate)

      expect(restored.id).to eq(archived.id)
      expect(restored.reload.deleted_at).to be_nil
      expect(restored.name).to eq('French restored')
      expect(translation.reload.language_id).to eq(archived.id)
    end

    it 'returns nil when no archived language uses the requested code' do
      candidate = build(:language, code: 'fr', status: 'inactive')

      expect(described_class.restore_retired(candidate)).to be_nil
    end

    it 'keeps the uniqueness protection for active languages' do
      create(:language, name: 'French active draft', code: 'fr', flag_iso: 'fr', status: 'inactive')
      candidate = build(:language, name: 'Other French', code: 'fr', flag_iso: 'ca', status: 'inactive')

      expect(candidate).not_to be_valid
      expect(candidate.errors[:code]).to be_present
    end
  end

  describe 'flag URLs' do
    let(:language) { build(:language, flag_iso: 'mx') }

    it 'returns a fingerprinted local flag asset instead of an external URL' do
      expect(language.flag_url).to include('/assets/flags/mx')
      expect(language.flag_url).not_to include('flagcdn.com')
    end

    it 'returns a density-independent local SVG source set' do
      expect(language.flag_srcset).to eq("#{language.flag_url} 1x")
    end

    it 'uses a neutral SVG for an unknown country code' do
      language.flag_iso = 'zz'
      expect(language.flag_url).to include('/assets/flags/unknown')
    end
  end

  describe 'scopes' do
    before do
      create(:language, :english)
      create(:language, code: 'es', name: 'Español', flag_iso: 'mx')
      create_list(:language, 1, status: 'inactive')
      create(:language, deleted_at: Time.current)
    end

    it 'available returns active languages' do
      expect(Language.available.count).to eq(2)
    end

    it 'not_deleted excludes soft-deleted languages' do
      expect(Language.not_deleted.count).to eq(3)
    end
  end

  it 'returns field errors and leaves the archived row intact when restoration fails' do
    archived = create(:language, code: 'fr', flag_iso: 'fr', name: 'French')
    archived.update!(deleted_at: Time.current)
    candidate = build(:language, code: 'fr', flag_iso: '123', name: 'Replacement')

    expect(described_class.restore_retired(candidate)).to be(false)
    expect(candidate.errors[:flag_iso]).to be_present
    expect(described_class.with_deleted.find(archived.id)).to have_attributes(name: 'French', flag_iso: 'fr')
    expect(described_class.not_deleted.where(code: 'fr')).not_to exist
  end
end
