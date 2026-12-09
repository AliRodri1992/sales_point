# frozen_string_literal: true

require 'minitest/autorun'
require 'active_support/all'
require 'stringio'
require_relative '../app/services/products/open_food_facts'

class OpenFoodFactsTest < Minitest::Test
  def parse(status, body, locale: :es)
    raw = "HTTP/1.1 #{status}\r\nContent-Length: #{body.bytesize}\r\n\r\n#{body}"
    socket = Net::BufferedIO.new(StringIO.new(raw))
    response = Net::HTTPResponse.read_new(socket)
    result = nil
    response.reading_body(socket, true) { result = Products::OpenFoodFacts.send(:parse_response, response, locale) }
    result
  end

  def test_extracts_only_reviewable_fields_and_preserves_package_quantity_as_text
    image = 'https://images.openfoodfacts.org/images/products/301/762/042/2003/front_es.9.400.jpg'
    product = { product_name_es: 'Agua', product_name: 'Water', brands: 'Example', quantity: '600 ml',
                image_front_url: image, price: 30, units: 12 }
    result = parse('200 OK', JSON.generate(product: product))
    assert_equal({ state: 'suggestions',
                   fields: { name: 'Agua', brand: 'Example', package_content: '600 ml',
                             open_food_facts_image: image } },
                 result)
  end

  def test_partial_data_falls_back_to_the_generic_name_and_filters_untrusted_images
    product = { product_name: 'Water', image_front_url: 'https://example.com/image.jpg', brands: [] }
    assert_equal({ state: 'suggestions', fields: { name: 'Water' } }, parse('200 OK', JSON.generate(product: product)))
  end

  def test_missing_products_and_empty_results
    assert_equal({ state: 'missing' }, parse('404 Not Found', '{}'))
    assert_equal({ state: 'missing' }, parse('200 OK', '{"product":{}}'))
  end

  def test_bad_responses_are_not_data
    assert_nil parse('429 Too Many Requests', '{}')
    assert_nil parse('503 Service Unavailable', '{}')
    assert_nil parse('200 OK', '[]')
    assert_nil parse('200 OK', ' ' * 128_001)
  end

  def test_internal_identifiers_never_require_http
    assert_equal({ state: 'unsupported' }, Products::OpenFoodFacts.call('BOX-12', locale: :es))
    assert_match Products::OpenFoodFacts::CODE, '0012345678905'
  end
end
