class AddColorToCargos < ActiveRecord::Migration[8.1]
  def change
    add_column :cargos, :color, :string, default: 'success'
  end
end
