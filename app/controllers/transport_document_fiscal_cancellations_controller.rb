class TransportDocumentFiscalCancellationsController < BaseController
  has_scope :by_number, as: :number
  has_scope :by_plate, as: :plate

  def index
    authorize!(:read, :transport_documents)

    @transport_documents = listing_page(
      apply_sort(apply_scopes(fiscally_canceled_documents), fiscal_cancellation_recorded_at: :desc, id: :desc, except: %w[net])
        .preload(:fiscal_cancellation_recorded_by, taker: :customer_group),
    )
  end

  def new
    authorize!(:update, :transport_documents)

    @fiscal_cancellation_form = TransportDocumentFiscalCancellationForm.new(transport_document: active_document)

    render formats: :turbo_stream
  end

  def create
    authorize!(:update, :transport_documents)

    @fiscal_cancellation_form = TransportDocumentFiscalCancellationForm.new(transport_document: active_document, user: current_user, **fiscal_cancellation_params)

    if @fiscal_cancellation_form.save
      redirect_to fiscal_cancellations_transport_documents_path, notice: t('.success', number: @fiscal_cancellation_form.transport_document.number)
    else
      render formats: :turbo_stream, status: :unprocessable_content
    end
  end

  def destroy
    authorize!(:update, :transport_documents)

    transport_document = fiscally_canceled_documents.find(params.expect(:transport_document_id))

    if transport_document.validate_revert_fiscal_cancellation
      redirect_to fiscal_cancellations_transport_documents_path, notice: t('.success', number: transport_document.number)
    else
      redirect_to fiscal_cancellations_transport_documents_path, alert: transport_document.errors.full_messages.to_sentence
    end
  end

  private

  def fiscally_canceled_documents
    current_tenant.atua_transport_documents.fiscally_canceled
  end

  def active_document
    current_tenant.atua_transport_documents.active.find(params.expect(:transport_document_id))
  end

  def fiscal_cancellation_params
    params.expect(transport_document_fiscal_cancellation: %i[canceled_on note]).to_h.symbolize_keys
  end
end
