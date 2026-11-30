# frozen_string_literal: true

module TranslationBackups
  class Catalog
    class InvalidSource < StandardError; end

    attr_reader :locale, :tree

    def initialize(locale, paths: I18n.load_path)
      @locale = locale.to_s
      @tree = {}
      root = Rails.root.join('config/locales').expand_path.to_s
      paths.each do |path|
        file = File.expand_path(path)
        next unless file.start_with?("#{root}/") && file.end_with?('.yml', '.yaml')

        merge_file(file)
      end
    rescue Psych::Exception, SystemCallError => e
      raise InvalidSource, e.message
    end

    def entries
      raw_entries.transform_values { |value| self.class.text(value) }
    end

    def digests
      @digests ||= raw_entries.transform_values { |value| Digest::SHA256.hexdigest(value.to_json) }
    end

    def yaml
      YAML.dump(locale => tree)
    end

    def self.text(value)
      value.is_a?(String) ? value : value.to_json
    end

    private

    def raw_entries
      @raw_entries ||= flatten(tree)
    end

    def merge_file(file)
      content = YAML.safe_load_file(file, permitted_classes: [Date, Time, Symbol], aliases: true)
      return unless content.is_a?(Hash)

      section = content[locale]
      return unless section

      raise InvalidSource, 'Invalid locale structure' unless section.is_a?(Hash)

      @tree.deep_merge!(section.deep_stringify_keys)
    end

    def flatten(hash, prefix = nil, result = {})
      hash.each do |key, value|
        name = [prefix, key].compact.join('.')
        raise InvalidSource, 'Invalid translation key' if name.blank? || name.length > 255

        if value.is_a?(Hash)
          flatten(value, name, result)
        else
          raise InvalidSource, 'Duplicate translation key' if result.key?(name)

          result[name] = value
        end
      end
      result
    end
  end
end
