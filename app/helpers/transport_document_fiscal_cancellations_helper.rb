module TransportDocumentFiscalCancellationsHelper
  def fiscal_cancellations_menu(transport_document)
    menus = []

    menus << fiscal_cancellation_revert_menu(transport_document) if can?(:update, :transport_documents)

    menus
  end

  def fiscal_cancellation_button(transport_document)
    return unless can?(:update, :transport_documents) && transport_document.fiscally_cancelable?

    link_to new_transport_document_fiscal_cancellation_path(transport_document), class: 'btn btn-outline-danger btn-round', data: { turbo_stream: true } do
      concat icon(:'slash-circle', class: 'me-2')
      concat t('transport_document_fiscal_cancellations.form.title')
    end
  end

  def fiscal_cancellations_link
    link_to fiscal_cancellations_transport_documents_path, class: 'btn btn-outline-secondary btn-round' do
      concat icon(:'slash-circle', class: 'me-2')
      concat t('transport_document_fiscal_cancellations.index.title')
    end
  end

  def fiscal_cancellation_author(transport_document)
    t('transport_document_fiscal_cancellations.index.author',
      name: tax_value(transport_document.fiscal_cancellation_recorded_by&.name), time: tax_time(transport_document.fiscal_cancellation_recorded_at))
  end

  private

  def fiscal_cancellation_revert_menu(transport_document)
    Menu.new(
      name: :revert_fiscal_cancellation,
      record: transport_document,
      url: transport_document_fiscal_cancellation_path(transport_document),
      icon: :'arrow-counterclockwise',
      data: {
        turbo_confirm: t('transport_document_fiscal_cancellations.index.confirm_revert', number: transport_document.number),
        turbo_method: :delete,
      },
    )
  end
end
