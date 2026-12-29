require 'rails_helper'

describe 'Work schedule day attachments', :hr, flipper: :hr do
  let!(:tenant) { create(:tenant) }
  let!(:hr_resource) { create(:resource, name: 'Módulo de RH', slug: 'hr', writable: false) }
  let!(:resource) { create(:resource, name: 'Escala de folgas', slug: 'work_schedules') }
  let!(:jose) { create(:employee, tenant:, name: 'JOSE SILVA', legal_id: '52998224725') }
  let(:pdf) { file_fixture('gallery/invoice.pdf').expand_path }
  let(:jpg) { file_fixture('gallery/truck.jpg').expand_path }
  let(:text_file) { file_fixture('gallery/notes.txt').expand_path }

  around { |example| travel_to(Time.zone.local(2026, 11, 25, 10)) { example.run } }

  def store_file(day, file, content_type)
    form = MedicalCertificateAttachmentForm.new(tenant: day.tenant, work_schedule_day: day,
                                                files: [Rack::Test::UploadedFile.new(file, content_type)])
    form.save
    day.reload.certificate_attachments.find_by!(filename: file.basename.to_s)
  end

  def open_leave_form
    visit work_schedule_path(jose, week: '2026-11-22')
    click_on 'Lançar folga ou afastamento'
  end

  def fill_in_leave(from, to)
    select 'Afastamento', from: 'Tipo'
    fill_in 'De', with: from
    fill_in 'Até', with: to
    select 'Atestado médico', from: 'Motivo do afastamento'
  end

  shared_examples 'entering a leave with its certificate' do
    scenario 'saves the PDF for every day of the period' do
      open_leave_form

      within_modal('#work_schedule_day_modal') do
        expect(page).to have_no_field('Atestado (PDF ou JPG)')
        fill_in_leave('2026-11-23', '2026-11-25')
        attach_file 'Atestado (PDF ou JPG)', pdf

        expect do
          click_on 'Lançar'
          expect(page.document).to have_text('Lançamento salvo na escala.')
        end.to change(WorkScheduleDay, :count).by(3).and change(Gallery::Item, :count).by(1)
      end

      expect(page).to have_text('Atestado anexado', count: 3)
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
      certificate = MedicalCertificate.sole
      expect(certificate).to have_attributes(tenant:, employee: jose)
      expect(certificate.work_schedule_days.order(:date).pluck(:date, :kind_type, :leave_reason_type)).to eq(
        (Date.new(2026, 11, 23)..Date.new(2026, 11, 25)).map { |date| [date, 'leave', 'medical_certificate'] },
      )
      expect(certificate.attachments.sole).to have_attributes(filename: 'invoice.pdf', content_type: 'application/pdf', uploaded_by: owner)
    end
  end

  context 'when the owner is signed in', :js do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }

    before { login_as(owner, scope: :user) }

    it_behaves_like 'entering a leave with its certificate'

    context 'when on a phone' do
      before { use_mobile_screen }

      it_behaves_like 'entering a leave with its certificate'
    end

    scenario 'refuses a file that is not a PDF or a JPG and enters nothing' do
      open_leave_form

      within_modal('#work_schedule_day_modal') do
        fill_in_leave('2026-11-23', '2026-11-23')
        attach_file 'Atestado (PDF ou JPG)', text_file
        click_on 'Lançar'

        expect(page).to have_text('O arquivo notes.txt não é um PDF ou JPG.')
        expect(page).to have_field('Atestado (PDF ou JPG)')
      end
      expect([WorkScheduleDay.count, MedicalCertificate.count, Gallery::Item.count]).to eq([0, 0, 0])
    end

    scenario 'explains why a day off does not accept a certificate' do
      open_leave_form

      within_modal('#work_schedule_day_modal') do
        select 'Atestado médico', from: 'Motivo do afastamento'
        attach_file 'Atestado (PDF ou JPG)', pdf
        click_on 'Lançar'

        expect(page).to have_text('O arquivo do atestado só pode ser anexado a um afastamento por atestado médico.')
      end
      expect([WorkScheduleDay.count, Gallery::Item.count]).to eq([0, 0])
    end

    context 'when a leave was entered without its certificate' do
      let!(:days) { [23, 24].map { |day| create(:work_schedule_day, :leave, employee: jose, date: Date.new(2026, 11, day)) } }

      scenario 'attaches a JPG later to the whole period' do
        visit work_schedule_path(jose, week: '2026-11-22')
        expect(page).to have_link('Ver o lançamento de 24/11/2026')
        expect(page).to have_no_text('Atestado anexado')
        click_on 'Ver o lançamento de 24/11/2026'

        within_modal('#work_schedule_day_entry_modal') do
          expect(page).to have_text('Nenhum arquivo anexado.')
          click_on 'Anexar'
          expect(page).to have_text('não pode ficar em branco')

          attach_file 'Atestado (PDF ou JPG)', text_file
          click_on 'Anexar'
          expect(page).to have_text('O arquivo notes.txt não é um PDF ou JPG.')

          attach_file 'Atestado (PDF ou JPG)', jpg
          click_on 'Anexar'
        end

        expect(page).to have_text('Atestado anexado com sucesso.')
        expect(page).to have_css('#work_schedule_days small', text: 'Atestado anexado', count: 2)
        expect(MedicalCertificate.sole.work_schedule_days).to match_array(days)
        expect(Gallery::Item.sole).to have_attributes(filename: 'truck.jpg', content_type: 'image/jpeg', uploaded_by: owner)
      end
    end

    context 'when the leave has a certificate' do
      let!(:day) { create(:work_schedule_day, :leave, employee: jose, date: Date.new(2026, 11, 24)) }
      let!(:attachment) { store_file(day, pdf, 'application/pdf') }

      before do
        visit work_schedule_path(jose, week: '2026-11-22')
        click_on 'Ver o lançamento de 24/11/2026'
      end

      scenario 'removes only the file' do
        within_modal('#work_schedule_day_entry_modal') do
          expect(dl_to_hash('#work_schedule_day_data')).to eq(
            'Data' => '24/11/2026 (terça-feira)', 'Tipo' => 'Afastamento', 'Motivo do afastamento' => 'Atestado médico',
            'Observações' => '-'
          )
          expect(page).to have_link('invoice.pdf', href: work_schedule_day_attachment_path(day, attachment))
          accept_confirm('Tem certeza que deseja excluir o arquivo invoice.pdf?') do
            find("##{ActionView::RecordIdentifier.dom_id(attachment)} a[data-turbo-method='delete']").click
          end
        end

        expect(page).to have_text('Arquivo excluído com sucesso.')
        expect([WorkScheduleDay.count, Gallery::Item.count]).to eq([1, 0])
      end

      scenario 'warns that removing the last day also removes the file' do
        within_modal('#work_schedule_day_entry_modal') do
          accept_confirm('Este é o último dia do atestado.') { click_on 'Excluir lançamento' }
        end

        expect(page).to have_text('Lançamento excluído da escala.')
        expect([WorkScheduleDay.count, MedicalCertificate.count, Gallery::Item.count]).to eq([0, 0, 0])
      end
    end
  end

  context 'when a user can only read the schedule' do
    let!(:operator) { create(:user, tenant:) }
    let!(:day) { create(:work_schedule_day, :leave, employee: jose, date: Date.new(2026, 11, 24)) }
    let!(:attachment) { store_file(day, pdf, 'application/pdf') }

    before do
      create(:access, user: operator, resource: hr_resource, creates: false)
      create(:access, user: operator, resource:, creates: false)
      login_as(operator, scope: :user)
    end

    scenario 'opens the file but cannot attach or remove one' do
      visit work_schedule_day_attachment_path(day, attachment)

      expect(page.status_code).to eq(200)
      expect(page.response_headers['Content-Type']).to include('application/pdf')
      expect(page.response_headers['Content-Disposition']).to include('inline')

      page.driver.header('Accept', 'text/vnd.turbo-stream.html')
      visit work_schedule_day_path(day)

      expect(page.body).to include('invoice.pdf')
      expect(page.body).not_to include('medical_certificate_attachment_form')
      expect(page.body).not_to include('data-turbo-method="delete"')

      page.driver.header('Accept', 'text/html')
      expect do
        page.driver.submit :post, work_schedule_day_attachments_path(day),
                           { medical_certificate_attachment: { files: [Rack::Test::UploadedFile.new(jpg, 'image/jpeg')] } }
        page.driver.submit :delete, work_schedule_day_attachment_path(day, attachment), {}
      end.not_to change(Gallery::Item, :count)
    end
  end

  context 'when the storage is not configured' do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }

    before do
      allow(R2).to receive(:disk?).and_return(false)
      login_as(owner, scope: :user)
      page.driver.header('Accept', 'text/vnd.turbo-stream.html')
    end

    scenario 'shows a warning in place of the field and still enters the leave' do
      visit new_work_schedule_day_path(employee_id: jose.id)

      expect(page.body).to include('O armazenamento de arquivos (Cloudflare R2) não está configurado.')
      expect(page.body).not_to include('type="file"')

      expect do
        page.driver.submit :post, work_schedule_days_path,
                           { work_schedule_day: { employee_id: jose.id, kind_type: 'leave', start_on: '2026-11-24',
                                                  leave_reason_type: 'medical_certificate' } }
      end.to change(WorkScheduleDay, :count).by(1)

      expect(WorkScheduleDay.sole).to have_attributes(tenant:, employee: jose, date: Date.new(2026, 11, 24), kind_type: 'leave',
                                                      leave_reason_type: 'medical_certificate', medical_certificate: nil)
    end
  end

  context 'when a user has no access to the schedule' do
    let!(:operator) { create(:user, tenant:) }
    let!(:day) { create(:work_schedule_day, :leave, employee: jose, date: Date.new(2026, 11, 24)) }
    let!(:attachment) { store_file(day, pdf, 'application/pdf') }

    before do
      create(:access, user: operator, resource: hr_resource, creates: false)
      login_as(operator, scope: :user)
    end

    scenario 'does not open the file' do
      visit work_schedule_day_attachment_path(day, attachment)

      expect(page.response_headers['Content-Type']).not_to include('application/pdf')
    end
  end

  context 'when the certificate belongs to another tenant' do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }
    let!(:own_day) { create(:work_schedule_day, :leave, employee: jose, date: Date.new(2026, 11, 24)) }
    let!(:stranger_day) { create(:work_schedule_day, :leave, employee: create(:employee, legal_id: '11144477735')) }
    let!(:attachment) { store_file(stranger_day, pdf, 'application/pdf') }

    scenario 'answers not found, even through a day of the tenant' do
      [stranger_day, own_day].each do |day|
        login_as(owner, scope: :user)
        visit work_schedule_day_attachment_path(day, attachment)
        expect(page.status_code).to eq(404)

        login_as(owner, scope: :user)
        page.driver.submit :delete, work_schedule_day_attachment_path(day, attachment), {}
        expect(page.status_code).to eq(404)
      end
      expect(Gallery::Item.count).to eq(1)
    end
  end
end
