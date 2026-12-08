# frozen_string_literal: true

class ChangeBookignCategoryKeysNull < ActiveRecord::Migration[8.1]
  def change
    up_only do
      BookingCategory.where(key: [nil, '']).update_all(key: :default) # rubocop:disable Rails/SkipsModelValidations
      change_column_null :booking_categories, :key, false
    end
  end
end
