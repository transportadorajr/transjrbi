require 'rails_helper'

RSpec.describe TimeCardImportForm do
  let!(:tenant) { create(:tenant) }
  let!(:jose) { create(:employee, tenant:, name: 'JOSE SILVA', legal_id: '52998224725') }
  let!(:ana) { create(:employee, tenant:, name: 'ANA PAULA', legal_id: '11144477735') }
  let(:days) { [['03/11/2026 - Ter', '08:00', '12:00', '13:00', '17:00', '08:00']] }

  describe '#save' do
    it 'imports every time card file' do
      files = [Rack::Test::UploadedFile.new(secullum_time_card_file(name: 'JOSE SILVA', legal_id: '52998224725', days:), original_filename: 'jose.xlsx'),
               Rack::Test::UploadedFile.new(secullum_time_card_file(name: 'ANA PAULA', legal_id: '11144477735', days:), original_filename: 'ana.xlsx')]
      form = described_class.new(tenant:, files:)

      expect { form.save }.to change(TimeCard, :count).by(2)

      expect(form.result).to have_attributes(imported: [jose, ana], errors: [])
    end

    it 'requires the files' do
      form = described_class.new(tenant:, files: [''])

      expect(form.save).to be_falsey
      expect(form.errors.full_messages).to eq(['Arquivos do cartão ponto não pode ficar em branco'])
    end

    it 'rejects a file that is not an Excel spreadsheet' do
      file = Rack::Test::UploadedFile.new(secullum_time_card_file(name: 'JOSE SILVA', legal_id: '52998224725', days:), original_filename: 'jose.csv')
      form = described_class.new(tenant:, files: [file])

      expect { form.save }.not_to change(TimeCard, :count)
      expect(form.errors.full_messages).to eq(['Arquivos do cartão ponto devem ser planilhas do Excel (.xlsx, .xls)'])
    end
  end
end
