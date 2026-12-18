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

    context 'when opening an order with attachments' do
      let!(:vehicle) { create(:atua_vehicle, tenant:, plate: 'GKT4567') }

      scenario 'saves the files with the new order' do
        visit new_maintenance_order_path
        find('input[name="maintenance_order[plate]"]', visible: false).set('GKT4567')
        fill_in 'KM', with: '452300'
        select 'Cavalo mecânico', from: 'Tipo de equipamento'
        select 'Corretiva', from: 'Tipo de manutenção'
        select 'Freios', from: 'Sistema afetado'
        fill_in 'Defeito relatado', with: 'Freio puxando para a direita'
        within('#attachments') do
          expect(page).to have_no_css('.attachment-card')
          attach_file 'Arquivos', [file_fixture('gallery/truck.jpg'), file_fixture('gallery/invoice.pdf')]
        end

        expect do
          click_on 'Abrir OS'
          expect(page).to have_text('OS 8 aberta com sucesso.')
        end.to change(MaintenanceOrder, :count).by(1).and change(Gallery::Item, :count).by(2)

        order = MaintenanceOrder.find_by!(number: 8)
        folder = order.gallery_folder
        expect(folder).to have_attributes(name: 'OS 8', path: 'manutencao/os-8', parent: have_attributes(name: 'Manutenção'))
        expect(folder.items.order(:filename).pluck(:filename, :content_type, :uploaded_by_id))
          .to eq([['invoice.pdf', 'application/pdf', owner.id], ['truck.jpg', 'image/jpeg', owner.id]])
        within('#attachments') { expect(attachment_names).to contain_exactly('truck.jpg', 'invoice.pdf') }
      end
    end

    context 'when the order has no attachments' do
      scenario 'shows the empty state on the order without an upload field' do
        visit maintenance_order_path(maintenance_order)

        within('#attachments') do
          expect(page).to have_text('Nenhum arquivo anexado a esta OS.')
          expect(page).to have_no_field('Arquivos')
        end
        expect(Gallery::Folder.count).to eq(0)
      end

      scenario 'saves the order without creating a folder' do
        visit edit_maintenance_order_path(maintenance_order)

        expect { click_on 'Salvar Alterações' }.not_to change(Gallery::Folder, :count)

        expect(page).to have_text('Ordem de serviço atualizada com sucesso.')
      end

      scenario 'attaches a photo and a PDF when editing the order' do
        visit edit_maintenance_order_path(maintenance_order)

        within('#attachments') do
          attach_file 'Arquivos', [file_fixture('gallery/truck.jpg'), file_fixture('gallery/invoice.pdf')]
        end

        expect { click_on 'Salvar Alterações' }.to change(Gallery::Item, :count).by(2).and change(Gallery::Folder, :count).by(2)

        expect(page).to have_current_path(maintenance_order_path(maintenance_order))
        folder = maintenance_order.reload.gallery_folder
        expect(folder).to have_attributes(name: 'OS 7', path: 'manutencao/os-7')
        photo = folder.items.find_by!(filename: 'truck.jpg')
        expect(photo).to have_attributes(tenant:, content_type: 'image/jpeg', uploaded_by: owner,
                                         byte_size: file_fixture('gallery/truck.jpg').size)
        expect(photo.key).to start_with('manutencao/os-7/')
        within('#attachments') do
          expect(attachment_names).to contain_exactly('truck.jpg', 'invoice.pdf')
          expect(page).to have_css("img.attachment-thumbnail[alt='truck.jpg']")
          expect(page).to have_css('.bi-file-earmark-pdf')
          expect(page).to have_no_link('Excluir')
        end
      end

      scenario 'refuses a file that is not an image or a PDF and keeps the order unchanged' do
        visit edit_maintenance_order_path(maintenance_order)
        fill_in 'Diagnóstico', with: 'Lonas gastas'
        within('#attachments') { attach_file 'Arquivos', file_fixture('gallery/notes.txt') }

        expect { click_on 'Salvar Alterações' }.not_to change(Gallery::Item, :count)

        expect(page).to have_text('O arquivo notes.txt não é uma imagem ou PDF.')
        expect(maintenance_order.reload.diagnosis).to be_nil
        expect(Gallery::Folder.count).to eq(0)
      end

      scenario 'refuses a file larger than the limit' do
        stub_const('MaintenanceOrderAttachmentForm::MAX_FILE_SIZE', 100)
        visit edit_maintenance_order_path(maintenance_order)
        within('#attachments') { attach_file 'Arquivos', file_fixture('gallery/truck.jpg') }

        expect { click_on 'Salvar Alterações' }.not_to change(Gallery::Item, :count)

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

      scenario 'shows only the files of the order, without the options to change them' do
        visit maintenance_order_path(maintenance_order)

        expect(Gallery::Item.count).to eq(2)
        within('#attachments') do
          expect(attachment_names).to eq(['freio.jpg'])
          expect(page).to have_no_link('Excluir')
          expect(page).to have_no_field('Arquivos')
        end
      end

      scenario 'adds more files to the folder of the order' do
        visit edit_maintenance_order_path(maintenance_order)
        within('#attachments') do
          expect(attachment_names).to eq(['freio.jpg'])
          attach_file 'Arquivos', file_fixture('gallery/invoice.pdf')
        end

        expect { click_on 'Salvar Alterações' }.to change(Gallery::Item, :count).by(1).and not_change(Gallery::Folder, :count)

        expect(folder.items.pluck(:filename)).to contain_exactly('freio.jpg', 'invoice.pdf')
      end

      scenario 'opens the file through a signed link' do
        visit maintenance_order_attachment_path(maintenance_order, photo)

        expect(page).to have_current_path(%r{\A/r2_files/})
        expect(page.response_headers['Content-Type']).to eq('image/jpeg')
        expect(page.body.b).to eq(file_fixture('gallery/truck.jpg').binread)
      end

      scenario 'does not open a file through another order' do
        visit maintenance_order_attachment_path(maintenance_order, other_photo)

        expect(page.status_code).to eq(404)
      end

      scenario 'removes a file when editing the order' do
        visit edit_maintenance_order_path(maintenance_order)

        within('#attachments') do
          expect { click_on 'Excluir' }.to change(Gallery::Item, :count).by(-1)
        end

        expect(page).to have_text('Arquivo excluído com sucesso.')
        expect(page).to have_current_path(edit_maintenance_order_path(maintenance_order))
        expect(Gallery::Item.exists?(photo.id)).to be(false)
        expect(client.path_for(photo.key)).not_to exist
        within('#attachments') { expect(page).to have_no_css('.attachment-card') }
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

    context 'when the order is finished' do
      let!(:maintenance_order) { create(:maintenance_order, tenant:, number: 7, status_type: 'finished', finished_at: Time.zone.local(2026, 11, 10, 17)) }
      let!(:photo) { create(:gallery_item, folder: create(:gallery_folder, tenant:, owner: maintenance_order), filename: 'freio.jpg') }

      scenario 'shows the files and does not remove them' do
        visit maintenance_order_path(maintenance_order)

        within('#attachments') { expect(attachment_names).to eq(['freio.jpg']) }

        expect do
          page.driver.submit :delete, maintenance_order_attachment_path(maintenance_order, photo), {}
        end.not_to change(Gallery::Item, :count)
        expect(page).to have_text('Esta OS já foi encerrada e não pode mais ser alterada.')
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

    scenario 'sees the files and cannot remove them' do
      visit maintenance_order_path(maintenance_order)

      within('#attachments') { expect(attachment_names).to eq(['freio.jpg']) }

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
      visit edit_maintenance_order_path(maintenance_order)

      within('#attachments') do
        expect(page).to have_text('O armazenamento de arquivos (Cloudflare R2) não está configurado.')
        expect(page).to have_no_field('Arquivos')
      end
    end
  end

  context 'when the order has several images', :js do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }
    let(:folder) { Gallery::FolderForCommand.call(maintenance_order) }
    let(:client) { R2::Client.for(tenant) }
    let!(:images) do
      %w[freio.jpg pneu.jpg].map.with_index do |filename, index|
        File.open(file_fixture('gallery/truck.jpg')) do |io|
          Gallery::UploadCommand.call(folder:, io:, filename:, content_type: 'image/jpeg', client:).tap do |item|
            item.update!(created_at: (index + 1).hours.ago)
          end
        end
      end
    end
    let!(:invoice) do
      create(:gallery_item, folder:, key: 'manutencao/os-7/nota.pdf', filename: 'nota.pdf', content_type: 'application/pdf')
    end
    let!(:heic_photo) do
      create(:gallery_item, folder:, key: 'manutencao/os-7/motor.heic', filename: 'motor.heic', content_type: 'image/heic',
                            created_at: 3.hours.ago)
    end

    before { login_as(owner, scope: :user) }

    def active_slide
      find('#attachment_carousel .carousel-item.active')
    end

    def attachment_path_of(item)
      maintenance_order_attachment_path(maintenance_order, item)
    end

    def open_thumbnail(filename)
      within('#attachments') { find(".attachment-preview[title='#{filename}']").click }
      expect(page).to have_css('#attachment_lightbox.show')
    end

    scenario 'opens the clicked image in a dark lightbox with the carousel' do
      visit maintenance_order_path(maintenance_order)

      expect(maintenance_order.attachments.count).to eq(4)
      expect(page).to have_css('#attachment_lightbox.attachment-lightbox', visible: :hidden)

      open_thumbnail('freio.jpg')

      within('#attachment_lightbox') do
        expect(page).to have_css('.modal-title', text: 'Visualizar anexos')
        expect(page).to have_css('#attachment_carousel .carousel-item', count: 3, visible: :all)
        within(active_slide) do
          expect(page).to have_css('.attachment-carousel-name', text: 'freio.jpg')
          expect(page).to have_text('2 de 3')
          expect(find('img.attachment-carousel-image')[:src]).to end_with(attachment_path_of(images.first))
          expect(page).to have_link('Abrir em nova aba', href: attachment_path_of(images.first))
        end
      end
      expect(page.evaluate_script("getComputedStyle(document.getElementById('attachment_lightbox')).backgroundColor"))
        .to eq('rgba(0, 0, 0, 0.85)')
    end

    scenario 'shows the PDF inside the lightbox' do
      visit maintenance_order_path(maintenance_order)

      open_thumbnail('nota.pdf')

      within(active_slide) do
        expect(page).to have_css('.attachment-carousel-name', text: 'nota.pdf')
        expect(page).to have_text('1 de 3')
        expect(find('object.attachment-carousel-document')[:data]).to end_with(attachment_path_of(invoice))
      end
    end

    scenario 'moves through the files going around the ends' do
      visit maintenance_order_path(maintenance_order)
      open_thumbnail('freio.jpg')

      within('#attachment_lightbox') do
        click_on 'Próximo anexo'
        within(active_slide) do
          expect(page).to have_css('.attachment-carousel-name', text: 'pneu.jpg')
          expect(page).to have_text('3 de 3')
          expect(find('img.attachment-carousel-image')[:src]).to end_with(attachment_path_of(images.last))
        end

        click_on 'Próximo anexo'
        within(active_slide) do
          expect(page).to have_css('.attachment-carousel-name', text: 'nota.pdf')
          expect(page).to have_text('1 de 3')
        end

        click_on 'Anexo anterior'
        within(active_slide) { expect(page).to have_css('.attachment-carousel-name', text: 'pneu.jpg') }
      end
      expect(page).to have_current_path(maintenance_order_path(maintenance_order))
    end

    scenario 'moves with the arrow keys and closes the lightbox' do
      visit maintenance_order_path(maintenance_order)
      open_thumbnail('nota.pdf')

      find_by_id('attachment_carousel').send_keys(:left)
      within(active_slide) { expect(page).to have_css('.attachment-carousel-name', text: 'pneu.jpg') }

      within('#attachment_lightbox') { find('.btn-close').click }
      expect(page).to have_no_css('#attachment_lightbox.show')
    end

    scenario 'shows every button of the lightbox in white' do
      visit maintenance_order_path(maintenance_order)
      open_thumbnail('freio.jpg')

      within('#attachment_lightbox') { expect(page).to have_link('Abrir em nova aba') }
      colors = page.evaluate_script(<<~JS)
        Array.from(document.querySelectorAll('#attachment_lightbox .carousel-item.active .btn, #attachment_lightbox .attachment-carousel-nav'))
          .map(button => getComputedStyle(button).backgroundColor)
      JS
      expect(colors).to eq(['rgb(255, 255, 255)'] * 3)
      expect(page.evaluate_script("getComputedStyle(document.querySelector('#attachment_lightbox .btn-close')).filter"))
        .to include('invert(1)')
    end

    scenario 'places the upload field right below the thumbnails when editing' do
      visit edit_maintenance_order_path(maintenance_order)

      gap = page.evaluate_script(<<~JS)
        document.querySelector('#attachments .input.file').getBoundingClientRect().top -
          document.querySelector('#attachments .attachment-grid').getBoundingClientRect().bottom
      JS
      expect(gap).to be_between(0, 8)
    end

    scenario 'keeps a file the browser cannot show out of the lightbox' do
      visit maintenance_order_path(maintenance_order)

      within('#attachments') do
        expect(find_link(title: 'motor.heic')[:target]).to eq('_blank')
        expect(find_link(title: 'motor.heic')['data-action']).to be_nil
      end
      expect(page).to have_no_css('.attachment-carousel-name', text: 'motor.heic', visible: :all)
    end

    scenario 'fits the lightbox on a phone' do
      visit maintenance_order_path(maintenance_order)
      use_mobile_screen
      open_thumbnail('freio.jpg')

      within('#attachment_lightbox') do
        click_on 'Próximo anexo'
        within(active_slide) { expect(page).to have_css('.attachment-carousel-name', text: 'pneu.jpg') }
      end
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
    end
  end

  context 'when the form is opened on a phone', :js do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }
    let!(:photo) do
      create(:gallery_item, folder: create(:gallery_folder, tenant:, owner: maintenance_order),
                            filename: 'foto-com-um-nome-bem-comprido-do-freio-dianteiro.pdf', content_type: 'application/pdf')
    end

    before { login_as(owner, scope: :user) }

    scenario 'shows the files in three columns and fits the screen' do
      visit edit_maintenance_order_path(maintenance_order)
      use_mobile_screen

      within('#attachments') do
        expect(page).to have_css('.col-4 .attachment-card')
        expect(page).to have_field('Arquivos')
      end
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
    end
  end
end
