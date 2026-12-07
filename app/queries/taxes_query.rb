# frozen_string_literal: true

class TaxesQuery
  SORTS = %w[name code rate tax_type factor_type status valid_from valid_to created_at].freeze
  FILTERS = %w[search status country_id tax_type factor_type validity price_included].freeze
  BOOLEAN_VALUES = %w[true false].freeze

  def initialize(scope, filters)
    @scope = scope
    @filters = filters
  end

  def call
    scope = search(@scope)
    scope = attributes(scope)
    validity(scope)
  end

  def sorted(scope)
    column = SORTS.include?(@filters[:sort]) ? @filters[:sort] : 'name'
    direction = @filters[:direction] == 'desc' ? :desc : :asc
    scope.order(column => direction, id: :asc)
  end

  private

  def search(scope)
    return scope if @filters[:search].blank?

    query = "%#{Tax.sanitize_sql_like(@filters[:search].strip.first(100))}%"
    scope.where('taxes.name ILIKE :query OR taxes.code ILIKE :query', query:)
  end

  def attributes(scope)
    scope = boolean_attributes(scope)
    scope = scope.where(tax_type: @filters[:tax_type]) if Tax.tax_types.key?(@filters[:tax_type])
    scope = scope.where(factor_type: @filters[:factor_type]) if Tax.factor_types.key?(@filters[:factor_type])
    scope = scope.where(country_id: @filters[:country_id]) if @filters[:country_id].to_s.match?(/\A\d{1,18}\z/)
    scope
  end

  def boolean_attributes(scope)
    %i[status price_included].each do |key|
      scope = scope.where(key => @filters[key] == 'true') if BOOLEAN_VALUES.include?(@filters[key])
    end
    scope
  end

  def validity(scope)
    case @filters[:validity]
    when 'current' then scope.valid_on
    when 'upcoming' then scope.where('valid_from > ?', Date.current)
    when 'ended' then scope.where(valid_to: ...Date.current)
    else scope
    end
  end
end
