# frozen_string_literal: true

# Apply Delta Emerald only to newly created accounts. Previously chosen themes
# remain untouched, including accounts using the former red default.
class ChangeDefaultUserThemeToDeltaEmerald < ActiveRecord::Migration[8.1]
  def change
    change_column_default :users, :theme, from: 'theme-material-red', to: 'theme-delta-emerald'
  end
end
