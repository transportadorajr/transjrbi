require 'rails_helper'

RSpec.describe MaintenanceOrderAttachmentForm do
  let(:tenant) { create(:tenant) }
  let(:user) { create(:user, tenant:) }
  let(:maintenance_order) { create(:maintenance_order, tenant:, number: 9) }
  let(:photo) { fixture_file_upload('gallery/truck.jpg', 'image/jpeg') }
  let(:invoice) { fixture_file_upload('gallery/invoice.pdf', 'application/pdf') }

  def build_form(files, order: maintenance_order)
    described_class.new(maintenance_order: order, uploaded_by: user, files:)
  end

  it 'saves every file in the folder of the order' do
    form = build_form([photo, invoice])

    expect { expect(form.save).to be(true) }.to change(Gallery::Item, :count).by(2).and change(Gallery::Folder, :count).by(2)

    expect(form.uploaded_count).to eq(2)
    expect(maintenance_order.attachments.order(:filename).pluck(:filename, :content_type, :uploaded_by_id))
      .to eq([['invoice.pdf', 'application/pdf', user.id], ['truck.jpg', 'image/jpeg', user.id]])
  end

  it 'ignores the blank value sent by the file field' do
    expect(build_form(['', photo]).save).to be(true)
    expect(maintenance_order.attachments.count).to eq(1)
  end

  it 'requires a file and creates no folder without one' do
    form = build_form([''])

    expect { expect(form.save).to be_falsey }.not_to change(Gallery::Folder, :count)
    expect(form.errors.full_messages).to include('Arquivos não pode ficar em branco')
  end

  it 'refuses a file that is not an image or a PDF, whatever its name' do
    fake = fixture_file_upload('gallery/notes.txt', 'image/jpeg')
    allow(fake).to receive(:original_filename).and_return('freio.jpg')
    form = build_form([fake])

    expect(form.save).to be_falsey
    expect(form.errors.full_messages).to eq(['O arquivo freio.jpg não é uma imagem ou PDF.'])
  end

  it 'refuses a file larger than the limit' do
    stub_const("#{described_class}::MAX_FILE_SIZE", 100)
    form = build_form([photo])

    expect(form.save).to be_falsey
    expect(form.errors.full_messages).to eq(['O arquivo truck.jpg passa de 0 MB.'])
  end

  it 'refuses more files than the limit at once' do
    stub_const("#{described_class}::MAX_FILES", 1)
    form = build_form([photo, invoice])

    expect(form.save).to be_falsey
    expect(form.errors.full_messages).to eq(['Arquivos devem ser no máximo 1 por envio'])
  end

  it 'refuses files on a cancelled order' do
    form = build_form([photo], order: create(:maintenance_order, tenant:, status_type: 'cancelled'))

    expect { expect(form.save).to be_falsey }.not_to change(Gallery::Item, :count)
    expect(form.errors.full_messages).to eq(['Não é possível anexar arquivos a uma OS cancelada.'])
  end

  it 'accepts files on a finished order' do
    expect(build_form([photo], order: create(:maintenance_order, tenant:, status_type: 'finished')).save).to be(true)
  end

  context 'when the storage fails in the middle of the upload' do
    let(:client) { R2::Client.for(tenant) }

    before do
      allow(R2::Client).to receive(:for).with(tenant).and_return(client)
      allow(client).to receive(:upload).and_call_original
      allow(client).to receive(:upload).with(hash_including(content_type: 'application/pdf')).and_raise(R2::RequestError, 'Falha no R2.')
      allow(client).to receive(:delete).and_call_original
    end

    it 'keeps no folder, no record and no file' do
      form = build_form([photo, invoice])

      expect { expect(form.save).to be(false) }.to not_change(Gallery::Item, :count).and not_change(Gallery::Folder, :count)

      expect(form.errors.full_messages).to eq(['Falha no R2.'])
      expect(client).to have_received(:delete).once
    end
  end
end
