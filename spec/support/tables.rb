module TablesHelper
  def html_table_to_rows(table: nil)
    page.document.synchronize do
      (table&.reload || first('table')).all('tr').map { |row| row.all('th,td').map { |cell| cell.text.squish } }
    end
  end

  def dl_to_hash(selector = 'dl')
    page.document.synchronize do
      within(selector) { all('dt,dd').map { |node| node.text.squish }.each_slice(2).to_h }
    end
  end
end

RSpec.configure do |config|
  config.include TablesHelper, type: :feature
end
