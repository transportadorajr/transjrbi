module MaintenanceOrderAttachmentsHelper
  DOCUMENT_ICONS = { 'application/pdf' => :'file-earmark-pdf' }.freeze
  DEFAULT_DOCUMENT_ICON = :'file-earmark'

  def maintenance_order_attachments_input(form_builder)
    return content_tag(:p, t('maintenance_order_attachments.storage_not_configured'), class: 'alert alert-warning mb-0') unless gallery_storage_ready?(form_builder.object.tenant)

    form_builder.input :attachment_files, as: :file, wrapper_html: { class: 'mb-0' }, input_html: { multiple: true, accept: MaintenanceOrderAttachmentForm::ACCEPT,
                                                                                                    class: 'form-control bg-light' }
  end

  def maintenance_order_form_attachments(maintenance_order_form, attachments)
    return unless maintenance_order_form.persisted? && attachments.any?

    maintenance_order_attachments_grid(attachments, maintenance_order: maintenance_order_form.maintenance_order, manageable: true,
                                                    gallery_class: 'mb-2')
  end

  def maintenance_order_attachments_grid(attachments, maintenance_order:, manageable:, gallery_class: nil)
    render 'maintenance_order_attachments/grid', attachments:, maintenance_order:, manageable:, gallery_class:,
                                                 viewable: attachments.select(&:viewable?)
  end

  def maintenance_order_attachment_carousel(maintenance_order, viewable)
    return if viewable.empty?

    render 'maintenance_order_attachments/carousel', maintenance_order:, viewable:
  end

  def maintenance_order_attachment_carousel_controls(viewable)
    return unless viewable.many?

    safe_join([attachment_carousel_control(:prev, :'chevron-left', :previous), attachment_carousel_control(:next, :'chevron-right', :next)])
  end

  def maintenance_order_attachment_slide_class(index)
    ['carousel-item', ('active' if index.zero?)]
  end

  def maintenance_order_attachment_slide_media(maintenance_order, attachment)
    path = maintenance_order_attachment_path(maintenance_order, attachment)
    return image_tag(path, alt: attachment.filename, loading: :lazy, class: 'attachment-carousel-image') unless attachment.pdf?

    content_tag(:object, attachment_document_fallback, type: Gallery::Item::PDF_CONTENT_TYPE, class: 'attachment-carousel-document',
                                                       aria: { label: attachment.filename },
                                                       data: { attachment_carousel_target: 'document', src: path })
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

  def maintenance_order_attachment_link_data(attachment, viewable)
    index = viewable.index(attachment)
    return { turbo: false } unless index

    { turbo: false, action: 'attachment-carousel#show:prevent', attachment_carousel_index_param: index }
  end

  def maintenance_order_attachment_details(attachment)
    safe_join([number_to_human_size(attachment.byte_size), l(attachment.created_at, format: :short)], ' · ')
  end

  def maintenance_order_attachment_menu(maintenance_order, attachment, manageable:)
    return [] unless manageable && can?(:update, :maintenance_orders) && maintenance_order.editable?

    [maintenance_order_attachment_destroy_menu(maintenance_order, attachment)]
  end

  private

  def attachment_carousel_control(slide, icon_name, label)
    title = t("maintenance_order_attachments.carousel.#{label}")

    button_tag icon(icon_name), type: 'button', title:, aria: { label: title },
                                class: "btn btn-light btn-icon attachment-carousel-nav attachment-carousel-#{slide}",
                                data: { bs_target: '#attachment_carousel', bs_slide: slide }
  end

  def attachment_document_fallback
    content_tag(:span, class: 'attachment-carousel-fallback') do
      safe_join([icon(:'file-earmark-pdf', class: 'attachment-document-icon'), t('maintenance_order_attachments.carousel.document_unavailable')])
    end
  end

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
