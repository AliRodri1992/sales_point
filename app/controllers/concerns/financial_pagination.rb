# frozen_string_literal: true

module FinancialPagination
  include FinancialListingFilters

  private

  def paginate_filtered_financial(scope, includes:, reference_column:)
    @unfiltered_count = scope.count
    @financial_sort_columns = %w[created_at] + [reference_column.to_s]
    @financial_sort_columns += scope.klass.column_names & %w[issued_on due_on paid_on]
    @financial_directory_preferences = financial_directory_preferences
    filtered = filter_financial_listing(scope, statuses: scope.klass.statuses.keys, reference_column:)
    paginate_financial(filtered, includes:)
  end

  def paginate_financial(scope, includes:)
    @total_records = scope.count
    @total_count = @total_records
    @per_page = table_page_size_for(controller_name)
    @total_pages = [(@total_records.to_f / @per_page).ceil, 1].max
    @page = params[:page].to_i.clamp(1, @total_pages)
    ordered_financial(scope.includes(*includes)).limit(@per_page).offset((@page - 1) * @per_page)
  end

  def financial_directory_preferences
    {
      sort: params[:sort].presence_in(@financial_sort_columns),
      direction: params[:direction].presence_in(%w[asc desc]),
      per_page: params[:per_page].presence_in(TablePagePreference::OPTIONS.map(&:to_s))
    }.compact
  end

  def ordered_financial(scope)
    column = params[:sort].presence_in(@financial_sort_columns || []) || 'created_at'
    direction = params[:direction] == 'asc' ? :asc : :desc
    scope.order(column => direction, id: :desc)
  end
end
