# frozen_string_literal: true

module TranslationBackups
  class Synchronize
    CHANGE_STATES = %w[new changed removed].freeze

    def initialize(backup)
      @backup = backup
    end

    def call
      @backup.language.with_lock do
        @backup.reload
        next false if @backup.completed? || @backup.failed?

        directory = Directory.new(@backup.language)
        raise Catalog::InvalidSource, 'Empty locale source' if directory.source.empty?

        changes = directory.rows.select { |row| CHANGE_STATES.include?(row[:status]) }
        write_changes(changes)
        complete(directory, changes)
        true
      end
    end

    private

    def write_changes(changes)
      removed, writable = changes.partition { |row| row[:status] == 'removed' }
      removed.each_slice(500) { |batch| archive(batch) }
      writable.each_slice(500) { |batch| write_batch(batch) }
    end

    def archive(batch)
      now = Time.current
      # rubocop:disable-next Rails/SkipsModelValidations
      @backup.language.translates.where(key: batch.pluck(:key)).update_all(deleted_at: now, updated_at: now)
    end

    def write_batch(batch)
      records = batch.map do |row|
        { language_id: @backup.language_id, key: row[:key], value: row[:value],
          yaml_value: row[:value], yaml_digest: row[:digest] }
      end
      # rubocop:disable-next Rails/SkipsModelValidations
      Translate.upsert_all(records, unique_by: :index_translates_on_language_id_and_key)
    end

    def complete(directory, changes)
      yaml = directory.catalog.yaml
      previous_values = changes.filter_map { |row| [row[:key], row[:backup]] unless row[:backup].nil? }.to_h
      @backup.update!(status: :completed, finished_at: Time.current, yaml_content: yaml,
                      checksum: Digest::SHA256.hexdigest(yaml), counts: directory.counts, previous_values:)
    end
  end
end
