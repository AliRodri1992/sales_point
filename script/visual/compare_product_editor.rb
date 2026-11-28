# frozen_string_literal: true

require 'json'
require 'vips'

directory = File.expand_path('../../tmp/product-visual-evidence', __dir__)
Dir[File.join(directory, '*-reference.json')].sort.each do |reference_path|
  base = reference_path.delete_suffix('-reference.json')
  reference = JSON.parse(File.read(reference_path))
  rails = JSON.parse(File.read("#{base}-initial.json"))
  raise "Viewport mismatch at #{base}" unless reference.fetch('viewport') == rails.fetch('viewport')

  label = File.basename(base)
  reference.fetch('elements').each do |key, expected|
    actual = rails.fetch('elements')[key]
    next unless actual

    changes = expected.keys.reject { |field| expected[field] == actual[field] }
    puts "E5 #{label} #{key} #{changes.to_h { |field| [field, [expected[field], actual[field]]] }.to_json}"
  end
  images = %w[reference initial].map { |state| Vips::Image.new_from_file("#{base}-#{state}.png").colourspace(:srgb) }
  height = images.map(&:height).max
  left, right = images.map { |image| image.embed(0, 0, image.width, height, extend: :white) }
  left.join(right, :horizontal).pngsave("#{base}-comparison.png")
  (left - right).abs.pngsave("#{base}-diff.png")
end
