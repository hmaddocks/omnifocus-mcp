# frozen_string_literal: true

# Bulk executor stand-in that always declines, forcing the sequential path.
class BatchOperationBulkSkip
  def run(*)
    nil
  end
end
