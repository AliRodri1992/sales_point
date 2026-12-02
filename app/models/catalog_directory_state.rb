# frozen_string_literal: true

# Counts must come from the same authorized base scope and filtered scope.
# Never infer the state from the presence of query parameters.
class CatalogDirectoryState
  attr_reader :unfiltered_count, :total_count

  def initialize(unfiltered_count:, total_count:)
    @total_count = [total_count.to_i, 0].max
    @unfiltered_count = [unfiltered_count.to_i, @total_count].max
  end

  def state
    return :results if results?
    return :no_matches if filters_visible?

    :initial_empty
  end

  def filters_visible? = unfiltered_count.positive?
  def results? = total_count.positive?
  def sort_visible? = results?
  def pagination_visible? = results?
  def no_matches? = state == :no_matches
  def initial_empty? = state == :initial_empty
  def empty? = !results?
end
