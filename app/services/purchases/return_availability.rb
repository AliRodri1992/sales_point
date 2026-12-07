# frozen_string_literal: true

module Purchases
  # Preview only. ProcessReturn rechecks quantities under locks.
  class ReturnAvailability
    def initialize(receipt)
      @receipt = receipt
    end

    def eligible?
      @receipt.posted? && @receipt.branch.operationally_active? && limits.values.any?(&:positive?)
    end

    def limits
      @limits ||= calculate_limits
    end

    def valid_lines?(lines)
      return false if lines.empty? || !eligible?

      grouped = lines.group_by { |line| [line.goods_receipt_item_id, line.stock_disposition] }
      grouped.all? do |key, items|
        items.all? { |item| valid_quantity?(item) } &&
          items.sum(&:quantity) <= limits.fetch(key, 0)
      end
    end

    private

    def valid_quantity?(item)
      return false unless item.quantity&.positive?

      product = item.goods_receipt_item&.purchase_order_item&.product
      product && (!product.tracking_serial? || item.quantity.frac.zero?)
    end

    def processed_quantities(ids)
      PurchaseReturnItem.joins(:purchase_return)
                        .where(goods_receipt_item_id: ids, purchase_returns: { status: 'processed' })
                        .group(:goods_receipt_item_id, :stock_disposition).sum(:quantity)
    end

    def calculate_limits
      entries = @receipt.goods_receipt_items.includes(purchase_order_item: :product).to_a
      ids = entries.map(&:id)
      used = processed_quantities(ids)
      physical = InventoryLot.where(goods_receipt_item_id: ids)
                             .group(:goods_receipt_item_id, :status).sum(:quantity)
      entries.each_with_object({}) do |entry, result|
        result.merge!(entry_limits(entry, used, physical))
      end
    end

    def entry_limits(entry, used, physical)
      { 'accepted' => ['available', entry.accepted_quantity],
        'quarantined' => ['quarantined', entry.damaged_quantity] }.to_h do |condition, (status, original)|
        key = [entry.id, condition]
        available = [physical.fetch([entry.id, status], 0), 0].max
        [key, (original - used.fetch(key, 0)).clamp(0, available)]
      end
    end
  end
end
