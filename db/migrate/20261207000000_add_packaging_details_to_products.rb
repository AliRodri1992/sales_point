# frozen_string_literal: true

class AddPackagingDetailsToProducts < ActiveRecord::Migration[8.1]
  def change
    change_table :products, bulk: true do |t|
      t.string :brand, limit: 150
      t.string :package_content, limit: 100
      t.string :open_food_facts_code, limit: 14
      t.string :open_food_facts_image
    end
  end
end
