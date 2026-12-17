require 'rails_helper'

describe 'Maintenance order attachments', :maintenance, flipper: :maintenance do
  let!(:tenant) { create(:tenant) }
  let!(:other_tenant) { create(:tenant, name: 'Outra Transportadora Ltda', trade_name: 'Outra') }
  let!(:resource) { create(:resource, name: 'Ordens de serviço', slug: 'maintenance_orders') }
  let!(:maintenance_resource) { create(:resource, name: 'Módulo de manutenção', slug: 'maintenance', writable: false) }
  let!(:maintenance_order) { create(:maintenance_order, tenant:, number: 7, plate: 'EXU1A23') }

  before { travel_to(Time.zone.local(2026, 11, 11, 10)) }

  def attachment_names
    all('.attachment-name').map(&:text)
  end

  context 'when the owner is signed in' do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }

    before { login_as(owner, scope: :user) }

    context 'when the order has no attachments' do
      scenario 'shows the empty state and creates no folder' do
        visit maintenance_order_path(maintenance_order)

        within('#attachments') { expect(page).to have_text('Nenhum arquivo anexado a esta OS.') }
        expect(Gallery::Folder.count).to eq(0)
      end

      scenario 'attaches a photo and a PDF to the order' do
        visit maintenance_order_path(maintenance_order)

        within('#attachments') do
          attach_file 'Arquivos', [file_fixture('gallery/truck.jpg'), file_fixture('gallery/invoice.pdf')]

          expect { click_on 'Enviar arquivos' }.to change(Gallery::Item, :count).by(2).and change(Gallery::Folder, :count).by(2)
        end

        expect(page).to have_text('2 arquivos anexados com sucesso.')
        folder = maintenance_order.reload.gallery_folder
        expect(folder).to have_attributes(name: 'OS 7', path: 'manutencao/os-7', parent: have_attributes(name: 'Manutenção'))
        photo = folder.items.find_by!(filename: 'truck.jpg')
        expect(photo).to have_attributes(tenant:, content_type: 'image/jpeg', uploaded_by: owner,
                                         byte_size: file_fixture('gallery/truck.jpg').size)
        expect(photo.key).to start_with('manutencao/os-7/')
        expect(folder.items.find_by!(filename: 'invoice.pdf').content_type).to eq('application/pdf')
        within('#attachments') do
          expect(attachment_names).to contain_exactly('truck.jpg', 'invoice.pdf')
          expect(page).to have_css("img.attachment-thumbnail[alt='truck.jpg']")
          expect(page).to have_css('.bi-file-earmark-pdf')
        end
      end

      scenario 'refuses a file that is not an image or a PDF' do
        visit maintenance_order_path(maintenance_order)

        within('#attachments') do
          attach_file 'Arquivos', file_fixture('gallery/notes.txt')

          expect { click_on 'Enviar arquivos' }.not_to change(Gallery::Item, :count)
        end

        expect(page).to have_text('O arquivo notes.txt não é uma imagem ou PDF.')
        expect(Gallery::Folder.count).to eq(0)
      end

      scenario 'refuses a file larger than the limit' do
        stub_const('MaintenanceOrderAttachmentForm::MAX_FILE_SIZE', 100)
        visit maintenance_order_path(maintenance_order)

        within('#attachments') do
          attach_file 'Arquivos', file_fixture('gallery/truck.jpg')

          expect { click_on 'Enviar arquivos' }.not_to change(Gallery::Item, :count)
        end

        expect(page).to have_text('O arquivo truck.jpg passa de 0 MB.')
      end
    end

    context 'when the order has attachments' do
      let(:folder) { Gallery::FolderForCommand.call(maintenance_order) }
      let(:client) { R2::Client.for(tenant) }
      let!(:photo) do
        File.open(file_fixture('gallery/truck.jpg')) do |io|
          Gallery::UploadCommand.call(folder:, io:, filename: 'freio.jpg', content_type: 'image/jpeg', client:)
        end
      end
      let!(:other_order) { create(:maintenance_order, tenant:, number: 8) }
      let!(:other_photo) do
        File.open(file_fixture('gallery/truck.jpg')) do |io|
          Gallery::UploadCommand.call(folder: Gallery::FolderForCommand.call(other_order), io:, filename: 'pneu.jpg',
                                      content_type: 'image/jpeg', client:)
        end
      end

      scenario 'shows only the files of the order' do
        visit maintenance_order_path(maintenance_order)

        expect(Gallery::Item.count).to eq(2)
        within('#attachments') { expect(attachment_names).to eq(['freio.jpg']) }
      end

      scenario 'opens the file through a signed link' do
        visit maintenance_order_path(maintenance_order)
        within('#attachments') { find('a.attachment-preview').click }

        expect(page).to have_current_path(%r{\A/r2_files/})
        expect(page.response_headers['Content-Type']).to eq('image/jpeg')
        expect(page.body.b).to eq(file_fixture('gallery/truck.jpg').binread)
      end

      scenario 'does not open a file through another order' do
        visit maintenance_order_attachment_path(maintenance_order, other_photo)

        expect(page.status_code).to eq(404)
      end

      scenario 'removes a file' do
        visit maintenance_order_path(maintenance_order)

        within('#attachments') do
          expect { click_on 'Excluir' }.to change(Gallery::Item, :count).by(-1)
        end

        expect(page).to have_text('Arquivo excluído com sucesso.')
        expect(Gallery::Item.exists?(photo.id)).to be(false)
        expect(client.path_for(photo.key)).not_to exist
        within('#attachments') { expect(page).to have_text('Nenhum arquivo anexado a esta OS.') }
      end

      context 'when the order has more files than a page holds' do
        let!(:recent_documents) do
          Array.new(11) do |index|
            create(:gallery_item, folder:, key: "manutencao/os-7/extra-#{index}.pdf", filename: "extra-#{index}.pdf",
                                  content_type: 'application/pdf', created_at: 1.day.ago)
          end
        end
        let!(:older_document) do
          create(:gallery_item, folder:, key: 'manutencao/os-7/extra-older.pdf', filename: 'extra-older.pdf',
                                content_type: 'application/pdf', created_at: 2.days.ago)
        end

        scenario 'paginates the files' do
          visit maintenance_order_path(maintenance_order)

          expect(maintenance_order.attachments.count).to eq(13)
          within('#attachments') do
            expect(attachment_names.size).to eq(12)
            expect(attachment_names).not_to include('extra-older.pdf')
          end

          visit maintenance_order_path(maintenance_order, attachments_page: 2)

          within('#attachments') { expect(attachment_names).to eq(['extra-older.pdf']) }
        end
      end
    end

    context 'when the order is cancelled' do
      let!(:maintenance_order) { create(:maintenance_order, tenant:, number: 7, status_type: 'cancelled') }
      let!(:photo) { create(:gallery_item, folder: create(:gallery_folder, tenant:, owner: maintenance_order), filename: 'freio.jpg') }

      scenario 'shows the files without the options to change them' do
        visit maintenance_order_path(maintenance_order)

        within('#attachments') do
          expect(attachment_names).to eq(['freio.jpg'])
          expect(page).to have_no_button('Enviar arquivos')
          expect(page).to have_no_link('Excluir')
        end

        expect do
          page.driver.submit :delete, maintenance_order_attachment_path(maintenance_order, photo), {}
        end.not_to change(Gallery::Item, :count)
        expect(page).to have_text('Não é possível alterar os anexos de uma OS cancelada.')
      end
    end

    context 'when the order belongs to another tenant' do
      let!(:other_order) { create(:maintenance_order, tenant: other_tenant) }
      let!(:other_photo) { create(:gallery_item, folder: create(:gallery_folder, tenant: other_tenant, owner: other_order)) }

      scenario 'does not open its files' do
        visit maintenance_order_attachment_path(other_order, other_photo)

        expect(page.status_code).to eq(404)
      end

      scenario 'does not remove its files' do
        visit maintenance_order_path(maintenance_order)

        expect do
          page.driver.submit :delete, maintenance_order_attachment_path(other_order, other_photo), {}
        end.not_to change(Gallery::Item, :count)
        expect(page.status_code).to eq(404)
      end
    end
  end

  context 'when a user can only read the maintenance orders' do
    let!(:reader) { create(:user, tenant:) }
    let!(:access) { create(:access, user: reader, resource:, reads: true, creates: false) }
    let!(:maintenance_access) { create(:access, user: reader, resource: maintenance_resource, creates: false) }
    let!(:photo) { create(:gallery_item, folder: create(:gallery_folder, tenant:, owner: maintenance_order), filename: 'freio.jpg') }

    before { login_as(reader, scope: :user) }

    scenario 'sees the files without the options to change them' do
      visit maintenance_order_path(maintenance_order)

      within('#attachments') do
        expect(attachment_names).to eq(['freio.jpg'])
        expect(page).to have_no_button('Enviar arquivos')
        expect(page).to have_no_link('Excluir')
      end

      expect do
        page.driver.submit :delete, maintenance_order_attachment_path(maintenance_order, photo), {}
      end.not_to change(Gallery::Item, :count)
    end
  end

  context 'when the storage is not configured in production' do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }

    before do
      allow(R2).to receive(:disk?).and_return(false)
      login_as(owner, scope: :user)
    end

    scenario 'warns about the storage instead of offering the upload' do
      visit maintenance_order_path(maintenance_order)

      within('#attachments') do
        expect(page).to have_text('O armazenamento de arquivos (Cloudflare R2) não está configurado.')
        expect(page).to have_no_button('Enviar arquivos')
      end
    end
  end

  context 'when the screen is opened on a phone', :js do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }
    let!(:photo) do
      create(:gallery_item, folder: create(:gallery_folder, tenant:, owner: maintenance_order),
                            filename: 'foto-com-um-nome-bem-comprido-do-freio-dianteiro.pdf', content_type: 'application/pdf')
    end

    before { login_as(owner, scope: :user) }

    scenario 'shows the files in two columns and fits the screen' do
      visit maintenance_order_path(maintenance_order)
      use_mobile_screen

      within('#attachments') do
        expect(page).to have_css('.col-6 .attachment-card')
        expect(page).to have_button('Enviar arquivos')
      end
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
    end
  end
end
