# frozen_string_literal: true

require 'net/http'
require 'json'

module Products
  class OpenFoodFacts
    CODE = /\A(?:\d{8}|\d{12,14})\z/
    IMAGE = %r{\Ahttps://images\.openfoodfacts\.org/images/products/(?:\d+/)+[a-zA-Z0-9_.-]+\.jpg\z}
    UNAVAILABLE = { state: 'unavailable' }.freeze

    def self.call(code, locale:)
      return { state: 'unsupported' } unless CODE.match?(code)

      Rails.cache.fetch(['open-food-facts-v3', locale, code], expires_in: 6.hours, skip_nil: true) do
        fetch_product(code, locale)
      end || UNAVAILABLE
    rescue IOError, SystemCallError, Timeout::Error, SocketError, OpenSSL::SSL::SSLError, JSON::ParserError, Net::HTTPBadResponse
      UNAVAILABLE
    end

    def self.fetch_product(code, locale)
      uri = URI("https://world.openfoodfacts.org/api/v3/product/#{code}")
      uri.query = URI.encode_www_form(fields: "product_name,product_name_#{locale},brands,quantity,image_front_url")
      request = Net::HTTP::Get.new(uri)
      request['Accept'] = 'application/json'
      request['User-Agent'] = 'DeltaPOS/1.0 (https://github.com/AliRodri1992/sales_point)'
      Net::HTTP.start(uri.host, 443, use_ssl: true, open_timeout: 2, read_timeout: 3, max_retries: 0) do |http|
        http.request(request) { |response| return parse_response(response, locale) }
      end
    end

    def self.parse_response(response, locale)
      return { state: 'missing' } if response.code == '404'
      return unless response.is_a?(Net::HTTPSuccess)

      body = +''
      response.read_body do |chunk|
        return nil if body.bytesize + chunk.bytesize > 128_000

        body << chunk
      end
      suggestions(JSON.parse(body), locale)
    end

    def self.suggestions(payload, locale)
      product = payload['product'] if payload.is_a?(Hash)
      return unless product.is_a?(Hash)

      fields = { name: product["product_name_#{locale}"].presence || product['product_name'],
                 brand: product['brands'], package_content: product['quantity'] }
      fields.select! { |_field, value| value.is_a?(String) && value.present? }
      image = product['image_front_url']
      fields[:open_food_facts_image] = image if valid_image?(image)
      return { state: 'missing' } if fields.empty?

      { state: 'suggestions', fields: fields }
    end

    def self.valid_image?(image)
      image.is_a?(String) && image.size <= 255 && IMAGE.match?(image)
    end
    private_class_method :fetch_product, :parse_response, :suggestions
  end
end
