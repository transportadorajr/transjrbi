module MedicalCertificatesHelper
  def medical_certificate_fields_class(day_form)
    day_form.leave_reason_type_medical_certificate? ? 'col-12' : 'col-12 d-none'
  end

  def medical_certificate_files_input(form_builder, field)
    return medical_certificate_storage_warning unless gallery_storage_ready?(form_builder.object.tenant)

    form_builder.input field, as: :file, required: false, hint: medical_certificate_files_hint, wrapper_html: { class: 'mb-0' },
                              input_html: { multiple: true, accept: MedicalCertificateAttachmentForm::ACCEPT, class: 'form-control bg-light' }
  end

  def medical_certificate_section(work_schedule_day, attachments, attachment_form)
    return unless work_schedule_day.medical_certificate?

    render 'work_schedule_day_attachments/section', work_schedule_day:, attachments:, attachment_form:
  end

  def medical_certificate_attachments_list(work_schedule_day, attachments)
    return content_tag(:p, t('medical_certificates.empty'), class: 'text-body-secondary mb-0') if attachments.empty?

    content_tag(:ul, class: 'list-group', id: 'medical_certificate_attachments') do
      render partial: 'work_schedule_day_attachments/attachment', collection: attachments, locals: { work_schedule_day: }
    end
  end

  def medical_certificate_attachment_form(work_schedule_day, attachments, attachment_form)
    return if cannot?(:create, :work_schedules) || attachments.size >= MedicalCertificateAttachmentForm::MAX_FILES

    render 'work_schedule_day_attachments/form', work_schedule_day:, attachment_form:
  end

  def medical_certificate_attachment_submit(form_builder)
    return unless gallery_storage_ready?(form_builder.object.tenant)

    form_builder.button :submit, t('medical_certificates.attach'), class: 'btn btn-outline-primary btn-round px-4 mt-3'
  end

  def medical_certificate_attachment_icon(attachment)
    icon(attachment.pdf? ? :'file-earmark-pdf' : :'file-earmark-image', class: 'me-2')
  end

  def medical_certificate_attachment_menu(work_schedule_day, attachment)
    return [] if cannot?(:destroy, :work_schedules)

    [Menu.new(
      name: :destroy,
      record: attachment,
      url: work_schedule_day_attachment_path(work_schedule_day, attachment),
      icon: :'x-circle',
      data: {
        turbo_confirm: t('medical_certificates.confirm_destroy', filename: attachment.filename),
        turbo_method: :delete,
      },
    )]
  end

  private

  def medical_certificate_storage_warning
    content_tag(:p, t('medical_certificates.storage_not_configured'), class: 'alert alert-warning mb-0')
  end

  def medical_certificate_files_hint
    t('medical_certificates.hint', count: MedicalCertificateAttachmentForm::MAX_FILES,
                                   size: MedicalCertificateAttachmentForm::MAX_FILE_SIZE / 1.megabyte)
  end
end
