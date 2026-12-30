require 'rails_helper'

RSpec.describe MedicalCertificateAttachmentForm do
  let(:tenant) { create(:tenant) }
  let(:employee) { create(:employee, tenant:) }
  let(:user) { create(:user, tenant:) }
  let!(:day) { create(:work_schedule_day, :leave, employee:) }
  let(:photo) { fixture_file_upload('gallery/truck.jpg', 'image/jpeg') }
  let(:document) { fixture_file_upload('gallery/invoice.pdf', 'application/pdf') }

  def build_form(files, work_schedule_day: day)
    described_class.new(tenant:, work_schedule_day:, uploaded_by: user, files:)
  end

  it 'saves a PDF and a JPG in the certificate of the day' do
    expect { expect(build_form([document, photo]).save).to be(true) }.to change(MedicalCertificate, :count).by(1)

    expect(day.reload.certificate_attachments.order(:filename).pluck(:filename, :content_type, :uploaded_by_id))
      .to eq([['invoice.pdf', 'application/pdf', user.id], ['truck.jpg', 'image/jpeg', user.id]])
  end

  it 'requires a file' do
    form = build_form([''])

    expect { expect(form.save).to be_falsey }.not_to change(MedicalCertificate, :count)
    expect(form.errors.full_messages).to eq(['Atestado (PDF ou JPG) não pode ficar em branco'])
  end

  it 'refuses a file that is not a PDF or a JPG, whatever its name' do
    fake = fixture_file_upload('gallery/notes.txt', 'image/jpeg')
    allow(fake).to receive(:original_filename).and_return('atestado.jpg')
    form = build_form([fake])

    expect(form.save).to be_falsey
    expect(form.errors.full_messages).to eq(['O arquivo atestado.jpg não é um PDF ou JPG.'])
  end

  it 'refuses a file larger than the limit' do
    stub_const("#{described_class}::MAX_FILE_SIZE", 100)
    form = build_form([photo])

    expect(form.save).to be_falsey
    expect(form.errors.full_messages).to eq(['O arquivo truck.jpg passa de 0 MB.'])
  end

  it 'counts the files already stored in the limit of the certificate' do
    stub_const("#{described_class}::MAX_FILES", 1)
    expect(build_form([photo]).save).to be(true)
    form = build_form([document], work_schedule_day: day.reload)

    expect { expect(form.save).to be_falsey }.not_to change(Gallery::Item, :count)
    expect(form.errors.full_messages).to eq(['Atestado (PDF ou JPG) deve ter no máximo 1 arquivos'])
  end

  it 'refuses a day that is not a medical certificate' do
    form = build_form([photo], work_schedule_day: create(:work_schedule_day, employee:, date: Date.new(2026, 11, 30)))

    expect(form.save).to be_falsey
    expect(form.errors.full_messages).to eq(['Só é possível anexar arquivos a um afastamento por atestado médico.'])
  end

  context 'when the storage fails in the middle of the upload' do
    let(:client) { R2::Client.for(tenant) }

    before do
      allow(R2::Client).to receive(:for).with(tenant).and_return(client)
      allow(client).to receive(:upload).and_call_original
      allow(client).to receive(:upload).with(hash_including(content_type: 'application/pdf')).and_raise(R2::RequestError, 'Falha no R2.')
      allow(client).to receive(:delete).and_call_original
    end

    it 'keeps no certificate, no record and no file' do
      form = build_form([photo, document])

      expect { expect(form.save).to be(false) }.to not_change(Gallery::Item, :count).and not_change(MedicalCertificate, :count)

      expect(form.errors.full_messages).to eq(['Falha no R2.'])
      expect(client).to have_received(:delete).once
    end
  end
end
