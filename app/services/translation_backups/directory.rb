# frozen_string_literal: true

module TranslationBackups
  class Directory
    STATUSES = %w[synced new changed removed missing].freeze

    attr_reader :catalog, :stored

    def initialize(language)
      @catalog = Catalog.new(language.code)
      entries = language.translates.pluck(:key, :value, :yaml_value, :yaml_digest)
      @stored = entries.to_h do |key, value, baseline, digest|
        [key, [value, baseline, digest]]
      end
    end

    def rows
      @rows ||= build_rows
    end

    def counts
      summary = rows.group_by { |row| row[:status] }.transform_values(&:size)
      STATUSES.index_with { |status| summary.fetch(status, 0) }.merge(
        'total' => source.size, 'backed_up' => stored.size
      )
    end

    def source
      @source ||= catalog.entries
    end

    def filtered(search:, status:, prefix:, sort:, direction:)
      term = search.to_s[0, 200].downcase
      result = rows.select { |row| matches?(row, term, status, prefix.to_s[0, 100]) }
      column = %w[key status].include?(sort) ? sort.to_sym : :key
      result = result.sort_by { |row| [row[column], row[:key]] }
      direction == 'desc' ? result.reverse : result
    end

    private

    def build_rows
      keys = source.keys | stored.keys | default_keys
      keys.map do |key|
        { key:, value: source[key], backup: stored[key]&.first, status: state_for(key), digest: catalog.digests[key] }
      end
    end

    def state_for(key)
      return stored.key?(key) ? 'removed' : 'missing' unless source.key?(key)
      return 'new' unless stored.key?(key)

      stored[key] == [source[key], source[key], catalog.digests[key]] ? 'synced' : 'changed'
    end

    def default_keys
      return [] if catalog.locale == I18n.default_locale.to_s || source.empty?

      Catalog.new(I18n.default_locale).entries.keys
    end

    def matches?(row, term, status, prefix)
      (STATUSES.exclude?(status) || row[:status] == status) &&
        row[:key].start_with?(prefix) &&
        [row[:key], row[:value], row[:backup]].any? { |value| value.to_s.downcase.include?(term) }
    end
  end
end
