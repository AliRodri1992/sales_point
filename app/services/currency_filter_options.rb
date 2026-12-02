# frozen_string_literal: true

# The input must be the authorized, unfiltered relation for the directory.
class CurrencyFilterOptions
  def initialize(scope, column: :currency_id)
    @column = column
    @counts = scope.reorder(nil).group(column).count
  end

  def currencies
    @currencies ||= begin
      catalog = Currency.with_deleted
      active = catalog.where(active: true, deleted_at: nil)
      active.or(catalog.where(reference_key => @counts.keys.compact)).order(:code).to_a
    end
  end

  def options(value: reference_key, counts: false)
    currencies.map do |currency|
      data = { currency_symbol: currency.symbol.presence || currency.code }
      data[:currency_count] = @counts.fetch(currency.public_send(reference_key), 0) if counts
      ["#{currency.code} · #{currency.name}", currency.public_send(value), { data: }]
    end
  end

  private

  def reference_key = @column == :currency ? :code : :id
end
