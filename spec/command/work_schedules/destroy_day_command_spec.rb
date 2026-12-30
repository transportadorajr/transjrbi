require 'rails_helper'

RSpec.describe WorkSchedules::DestroyDayCommand do
  let(:employee) { create(:employee) }
  let(:client) { R2::Client.for(employee.tenant) }

  it 'removes an entry without a certificate' do
    day = create(:work_schedule_day, employee:)

    expect { described_class.call(day) }.to change(WorkScheduleDay, :count).by(-1)
  end

  context 'when the days have a certificate with a file' do
    let(:certificate) { create(:medical_certificate, employee:) }
    let!(:days) do
      [10, 11].map { |day| create(:work_schedule_day, :leave, employee:, date: Date.new(2026, 11, day), medical_certificate: certificate) }
    end
    let!(:item) { create(:gallery_item, folder: Gallery::FolderForCommand.call(certificate), key: "atestados/#{SecureRandom.uuid}.pdf") }

    before { client.upload(key: item.key, io: StringIO.new('pdf'), content_type: 'application/pdf') }

    it 'keeps the file while another day needs it and removes it with the last one' do
      expect { described_class.call(days.first) }.to change(WorkScheduleDay, :count).by(-1).and not_change(Gallery::Item, :count)
      expect(client.path_for(item.key)).to exist

      described_class.call(days.second.reload)

      expect([WorkScheduleDay.count, MedicalCertificate.count, Gallery::Item.count]).to eq([0, 0, 0])
      expect(Gallery::Folder.pluck(:key)).to eq(['medical_certificates'])
      expect(client.path_for(item.key)).not_to exist
    end

    it 'keeps the last day and the records when the storage refuses the removal' do
      days.first.destroy!
      allow(R2::Client).to receive(:for).and_return(client)
      allow(client).to receive(:delete).and_raise(R2::RequestError, 'falhou')

      expect { described_class.call(days.second) }.to raise_error(R2::RequestError)

      expect([WorkScheduleDay.count, MedicalCertificate.count, Gallery::Item.count]).to eq([1, 1, 1])
    end
  end
end
