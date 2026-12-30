class TransportDocumentsController < BaseController
  include CustomerOptions
  include ReturnPath

  has_scope :by_number, as: :number
  has_scope :by_document_kind, as: :document_kind
  has_scope :by_plate, as: :plate
  has_scope :by_driver, as: :driver_code
  has_scope :by_customer_group, as: :customer_group_id
  has_scope :by_taker, as: :customer_code
  has_scope :by_period_start, as: :start_date, unless: :issued_period?
  has_scope :by_period_end, as: :end_date, unless: :issued_period?
  has_scope :by_issued_start, as: :start_date, if: :issued_period?
  has_scope :by_issued_end, as: :end_date, if: :issued_period?

  def index
    authorize!(:read, :transport_documents)

    transport_documents = apply_scopes(current_tenant.atua_transport_documents.active.freights.not_canceled)
    @transport_documents = listing_page(sorted_transport_documents(transport_documents))
    @valid_count = transport_documents.count
    @groups = Dashboard::ListingGroups.for_transport_documents(transport_documents, dimension: params[:dimension], net: can?(:read, :freight_expenses))
    @drivers = current_tenant.atua_transport_documents.drivers
    @customer_groups = current_tenant.customer_groups.activated.order(:name)

    respond_with_listing(orientation: :landscape, xlsx: -> { transport_documents_sheet })
  end

  def customer_options
    authorize!(:read, :transport_documents)

    load_customer_options
  end

  def show
    authorize!(:read, :transport_documents)

    @transport_document = current_tenant.atua_transport_documents.active.preload(:empty_leg_disregarded_by).find(params.expect(:id))
    @ce_trip = current_tenant.atua_transport_documents.ce_trips.exists?(id: @transport_document.id)
    @manifests = @transport_document.linked_manifests.active.order(:issued_on, :number)
    @empty_legs = @transport_document.empty_legs.preload(:origin, :destination).order(:next_manifest_code)
    load_expenses if can?(:read, :expenses)
    load_net_freight if can?(:read, :freight_expenses)
  end

  def resync
    authorize!(:update, :transport_documents)

    transport_document = current_tenant.atua_transport_documents.active.find(params.expect(:id))
    issued_on = transport_document.issued_at&.to_date

    if Atua.enabled?(current_tenant) && issued_on
      Atua::ImportReportJob.perform_later(current_tenant.id, 'transport_documents', issued_on, issued_on)
      redirect_to transport_document_path(transport_document, return_to: return_origin), notice: t('.success', date: l(issued_on))
    else
      redirect_to transport_document_path(transport_document, return_to: return_origin), alert: t('.unavailable')
    end
  end

  def disregard_empty_leg
    authorize!(:update, :empty_legs)

    transport_document = current_tenant.atua_transport_documents.ce_trips.find(params.expect(:id))
    redirect_after_empty_leg_change(transport_document, transport_document.validate_disregard_empty_leg(current_user))
  end

  def regard_empty_leg
    authorize!(:update, :empty_legs)

    transport_document = current_tenant.atua_transport_documents.ce_trips.find(params.expect(:id))
    redirect_after_empty_leg_change(transport_document, transport_document.validate_regard_empty_leg)
  end

  private

  def issued_period?
    params[:period_type] == Atua::TransportDocument::ISSUED_PERIOD
  end

  def transport_documents_sheet
    transport_documents = @transport_documents.with_trip_manifest(current_tenant.id).preload(*Atua::TransportDocument::MANIFEST_ASSOCIATIONS)

    Export::Sheet.for(transport_documents, name: t('.title'), except: hidden_sort_columns)
  end

  def redirect_after_empty_leg_change(transport_document, changed)
    if changed
      redirect_to transport_document_path(transport_document, return_to: return_origin), notice: t('.success')
    else
      redirect_to transport_document_path(transport_document, return_to: return_origin), alert: transport_document.errors.full_messages.to_sentence
    end
  end

  def sorted_transport_documents(transport_documents)
    apply_sort(transport_documents.with_freight_totals,
               Atua::TransportDocument.arel_table[:posted_on].desc.nulls_last,
               Atua::TransportDocument.arel_table[:issued_at].desc.nulls_last,
               id: :desc, except: hidden_sort_columns)
      .preload(:driver, :origin_macro_region, :product_group, :complemented_transport_document, taker: :customer_group)
  end

  def hidden_sort_columns
    can?(:read, :freight_expenses) ? [] : %w[net]
  end

  def load_net_freight
    return if @transport_document.canceled? || @transport_document.vehicle_sale?

    @net_freight = NetFreight.for(current_tenant.atua_transport_documents.where(id: @transport_document.id))
    freight_expenses = @transport_document.freight_expenses

    @freight_expenses = freight_expenses.preload(:commission_rule, :tonnage_rate, :insurance_rate, :anticipation_rate).order(:kind_type, :id)
    @freight_expenses_total = Money.from_cents(freight_expenses.sum(:amount_cents))
  end

  def load_expenses
    allocations = @transport_document.expense_allocations.active
    expenses = Atua::Expense.arel_table

    @expense_allocations = allocations.preload(:expense).order(expenses[:posted_at].desc.nulls_last, expenses[:id].desc)
    @complements = @transport_document.complement_credits.order(:issued_at, :id)
    @expenses_total = Money.from_cents(allocations.sum(:amount_cents) - @complements.sum(:freight_cents)) + @transport_document.complement_transfer
  end
end
