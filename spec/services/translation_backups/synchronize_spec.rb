# frozen_string_literal: true

require 'rails_helper'

RSpec.describe TranslationBackups::Synchronize do
  let(:language) { create(:language, code: 'es', name: 'Español', flag_iso: 'mx') }
  let(:tree) { { 'test' => { 'new' => 'Nuevo', 'changed' => 'Actualizado', 'same' => 'Igual' } } }
  let(:catalog) do
    entries = { 'test.new' => 'Nuevo', 'test.changed' => 'Actualizado', 'test.same' => 'Igual' }
    digests = entries.transform_values { |value| Digest::SHA256.hexdigest(value.to_json) }
    instance_double(TranslationBackups::Catalog, locale: 'es', entries:, digests:, yaml: YAML.dump('es' => tree))
  end

  before do
    allow(TranslationBackups::Catalog).to receive(:new).with('es').and_return(catalog)
  end

  it 'writes only new and changed values, archives removed keys and stores a verified snapshot' do
    changed = create(:translate, language:, key: 'test.changed', value: 'Anterior', yaml_value: 'Anterior')
    same = create(:translate, language:, key: 'test.same', value: 'Igual', yaml_value: 'Igual',
                              yaml_digest: catalog.digests.fetch('test.same'))
    removed = create(:translate, language:, key: 'test.removed', value: 'Retirado')
    original_timestamp = same.updated_at
    backup = language.translation_backups.create!(kind: :sync)

    described_class.new(backup).call

    expect(backup.reload).to be_downloadable
    expect(changed.reload.value).to eq('Actualizado')
    expect(same.reload.updated_at).to eq(original_timestamp)
    expect(Translate.with_deleted.find(removed.id).deleted_at).to be_present
    expect(language.translates.find_by!(key: 'test.new').value).to eq('Nuevo')
    expect(backup.previous_values).to include('test.changed' => 'Anterior', 'test.removed' => 'Retirado')
    expect(backup.counts).to include('new' => 1, 'changed' => 1, 'removed' => 1, 'synced' => 1)
    expect(YAML.safe_load(backup.yaml_content)).to eq('es' => tree)
  end

  it 'is idempotent and leaves existing translation timestamps unchanged on a repeat sync' do
    first = language.translation_backups.create!(kind: :sync)
    described_class.new(first).call
    previous = language.translates.order(:id).pluck(:id, :updated_at)
    second = language.translation_backups.create!(kind: :sync)

    described_class.new(second).call

    expect(language.translates.order(:id).pluck(:id, :updated_at)).to eq(previous)
    expect(second.reload.counts).to include('new' => 0, 'changed' => 0, 'removed' => 0)
    expect(second.checksum).to eq(first.reload.checksum)
  end

  it 'rejects an empty source without deleting existing backups' do
    create(:translate, language:, key: 'test.keep', value: 'Keep')
    allow(catalog).to receive(:entries).and_return({})
    backup = language.translation_backups.create!(kind: :sync)

    expect { described_class.new(backup).call }.to raise_error(TranslationBackups::Catalog::InvalidSource)
    expect(language.translates.exists?(key: 'test.keep')).to be(true)
  end
end
