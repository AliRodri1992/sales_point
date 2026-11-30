# frozen_string_literal: true

module TranslationBackups
  class ImportCandidate
    MAX_BYTES = 1.megabyte
    MAX_DEPTH = 40

    def initialize(language, upload)
      @language = language
      @upload = upload
    end

    def call
      validate_upload
      parsed = YAML.safe_load(@upload.read(MAX_BYTES + 1), aliases: false)
      candidate = extract_locale(parsed)
      validate_tree(candidate)
      catalog = Catalog.new(@language.code)
      YAML.dump(@language.code => catalog.tree.deep_merge(candidate))
    rescue Psych::Exception, SystemStackError => e
      raise Catalog::InvalidSource, e.message
    end

    private

    def validate_upload
      return if @upload.respond_to?(:read) && @upload.respond_to?(:size) && @upload.size <= MAX_BYTES

      raise Catalog::InvalidSource, 'Invalid upload'
    end

    def extract_locale(parsed)
      if parsed.is_a?(Hash) && parsed.keys == [@language.code] && parsed[@language.code].is_a?(Hash) &&
         parsed[@language.code].present?
        return parsed[@language.code]
      end

      raise Catalog::InvalidSource, 'Invalid locale'
    end

    def validate_tree(value, depth = 0)
      raise Catalog::InvalidSource, 'Invalid YAML depth' if depth > MAX_DEPTH

      case value
      when Hash
        validate_hash(value, depth)
      when Array
        value.each { |child| validate_tree(child, depth + 1) }
      when String, Numeric, TrueClass, FalseClass, NilClass
        nil
      else
        raise Catalog::InvalidSource, 'Invalid YAML type'
      end
    end

    def validate_hash(value, depth)
      value.each do |key, child|
        raise Catalog::InvalidSource, 'Invalid YAML key' unless key.is_a?(String) && key.present?

        validate_tree(child, depth + 1)
      end
    end
  end
end
