# frozen_string_literal: true

module Purchases
  class BuildOrderFromRequest
    def self.call(request:, requested_by:)
      raise ArgumentError, 'An approved request is required' unless request.approved?

      order = PurchaseOrder.new(organization: request.organization, branch: request.branch,
                                purchase_request: request, requested_by:)
      request.purchase_request_items.each do |item|
        order.purchase_order_items.build(product: item.product, quantity: item.quantity,
                                         units_per_package: 1, unit_price: 0, discount_percent: 0,
                                         nonrecoverable_tax: 0)
      end
      order
    end
  end
end
