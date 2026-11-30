# frozen_string_literal: true

require 'rails_helper'

RSpec.describe TranslationBackups::ImportCandidate do
  let(:language) { build(:language, code: 'es') }

  it 'creates a reviewable merged YAML without changing the runtime translation' do
    original = I18n.t('admin.languages.index.title', locale: :es)
    upload = StringIO.new("es:\n  admin:\n    languages:\n      index:\n        title: Revisión\n")
    candidate = described_class.new(language, upload).call

    expect(YAML.safe_load(candidate).dig('es', 'admin', 'languages', 'index', 'title')).to eq('Revisión')
    expect(I18n.t('admin.languages.index.title', locale: :es)).to eq(original)
  end

  it 'rejects object tags and imports for another language' do
    ["en:\n  title: English\n", "es: !ruby/object:Object {}\n"].each do |yaml|
      expect { described_class.new(language, StringIO.new(yaml)).call }
        .to raise_error(TranslationBackups::Catalog::InvalidSource)
    end
  end
end
