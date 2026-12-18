module MaintenanceOrderAttachmentsHelper
  DOCUMENT_ICONS = { 'application/pdf' => :'file-earmark-pdf' }.freeze
  DEFAULT_DOCUMENT_ICON = :'file-earmark'

  def maintenance_order_attachments_input(form_builder)
    return content_tag(:p, t('maintenance_order_attachments.storage_not_configured'), class: 'alert alert-warning mb-0') unless gallery_storage_ready?(form_builder.object.tenant)

    form_builder.input :attachment_files, as: :file, input_html: { multiple: true, accept: MaintenanceOrderAttachmentForm::ACCEPT,
                                                                   class: 'form-control bg-light' }
  end

  def maintenance_order_form_attachments(maintenance_order_form, attachments)
    return unless maintenance_order_form.persisted? && attachments.any?

    render 'maintenance_order_attachments/grid', attachments:, maintenance_order: maintenance_order_form.maintenance_order, manageable: true
  end

  def maintenance_order_attachments_hint
    t('maintenance_order_attachments.hint', count: MaintenanceOrderAttachmentForm::MAX_FILES,
                                            size: MaintenanceOrderAttachmentForm::MAX_FILE_SIZE / 1.megabyte)
  end

  def maintenance_order_attachment_preview(maintenance_order, attachment)
    if attachment.previewable?
      image_tag(maintenance_order_attachment_path(maintenance_order, attachment), alt: attachment.filename, loading: :lazy,
                                                                                  class: 'attachment-thumbnail')
    else
      content_tag(:span, icon(DOCUMENT_ICONS.fetch(attachment.content_type, DEFAULT_DOCUMENT_ICON)), class: 'attachment-document-icon')
    end
  end

  def maintenance_order_attachment_link_data(attachment)
    return { turbo: false } unless attachment.previewable?

    {
      turbo: false,
      bs_toggle: 'modal',
      bs_target: '#attachment_viewer',
      image_viewer_target: 'image',
      image_viewer_name: attachment.filename,
      action: 'image-viewer#open',
    }
  end

  def maintenance_order_attachment_details(attachment)
    safe_join([number_to_human_size(attachment.byte_size), l(attachment.created_at, format: :short)], ' · ')
  end

  def maintenance_order_attachment_menu(maintenance_order, attachment, manageable:)
    return [] unless manageable && can?(:update, :maintenance_orders) && maintenance_order.editable?

    [maintenance_order_attachment_destroy_menu(maintenance_order, attachment)]
  end

  private

  def gallery_storage_ready?(tenant)
    R2.disk? || R2.configured?(tenant)
  end

  def maintenance_order_attachment_destroy_menu(maintenance_order, attachment)
    Menu.new(
      name: :destroy,
      record: attachment,
      url: maintenance_order_attachment_path(maintenance_order, attachment),
      icon: :'x-circle',
      data: {
        turbo_confirm: t('maintenance_order_attachments.confirm_destroy', filename: attachment.filename),
        turbo_method: :delete,
      },
    )
  end
end
