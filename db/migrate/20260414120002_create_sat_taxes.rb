# frozen_string_literal: true

# SAT CFDI 4.0 catalog. Keep historical keys available for dated CFDI validation.
class CreateSatTaxes < ActiveRecord::Migration[8.1]
  def change
    create_table :sat_taxes do |t|
      # SAT c_Impuesto; separate from operational Tax configurations.
      t.string :code, limit: 3, null: false
      t.string :description, limit: 255, null: false
      t.boolean :allows_withholding, null: false, default: false
      t.boolean :allows_transfer, null: false, default: false
      t.date :valid_from
      t.date :valid_to
      t.boolean :status, null: false, default: true
      t.timestamp :deleted_at
      t.timestamps
    end

    add_index :sat_taxes, :code, unique: true,
              where: 'deleted_at IS NULL', name: 'idx_sat_taxes_active_key'
    add_index :sat_taxes, :deleted_at
    add_index :sat_taxes, %i[valid_from valid_to], name: 'idx_sat_taxes_validity'

    add_check_constraint :sat_taxes,
                         'valid_from IS NULL OR valid_to IS NULL OR valid_to >= valid_from',
                         name: 'chk_sat_taxes_validity'
    add_check_constraint :sat_taxes,
                         "code ~ '^[0-9]{3}$'",
                         name: 'chk_sat_taxes_code_format'
  end
end
