class MakeEmptyLegsResourceWritable < ActiveRecord::Migration[8.1]
  def up
    execute "UPDATE resources SET writable = TRUE, updated_at = NOW() WHERE slug = 'empty_legs'"
  end

  def down
    execute "UPDATE resources SET writable = FALSE, updated_at = NOW() WHERE slug = 'empty_legs'"
  end
end
