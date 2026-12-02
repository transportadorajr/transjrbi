class TimeCardsController < BaseController
  include HrFeature

  IMPORT_ERRORS_SHOWN = 10

  has_scope :by_name, as: :name
  has_scope :by_company_type, as: :company_type

  def index
    authorize!(:read, :time_cards)

    @month = params[:month].presence || TimeCard.latest_month(current_tenant.time_cards)
    time_cards = apply_scopes(current_tenant.time_cards.by_month(@month).joins(:employee))
    @totals = TimeCard.totals(time_cards)
    @time_cards = listing_page(apply_sort(time_cards.preload(:employee), TimeCard.sort_text(Employee.arel_table[:name]).asc, :start_on, :id))
    @time_card_import_form = TimeCardImportForm.new(tenant: current_tenant)

    respond_with_listing(orientation: :landscape, xlsx: -> { Export::Sheet.for(@time_cards, name: t('.title'), except: TimeCard::TOTALS.map(&:to_s)) })
  end

  def show
    authorize!(:read, :time_cards)

    @time_card = current_tenant.time_cards.preload(:employee).find(params.expect(:id))
    @days = listing_page(@time_card.days)

    respond_with_listing(orientation: :landscape, xlsx: -> { time_card_days_sheet })
  end

  def import
    authorize!(:create, :time_cards)

    form = TimeCardImportForm.new(tenant: current_tenant, files: params.dig(:time_card_import, :files))

    if form.save
      redirect_to time_cards_path, notice: import_notice(form.result), alert: import_alert(form.result.errors)
    else
      redirect_to time_cards_path, alert: form.errors.full_messages.to_sentence
    end
  end

  private

  def time_card_days_sheet
    Export::Sheet.for(@days, name: @time_card.employee.name.truncate(31, omission: ''), except: TimeCard::TOTALS.map(&:to_s))
  end

  def import_notice(result)
    t('.success', count: result.imported.size) if result.imported.any?
  end

  def import_alert(errors)
    hidden = errors.size - IMPORT_ERRORS_SHOWN
    shown = errors.first(IMPORT_ERRORS_SHOWN)
    shown << t('time_cards.import.more_errors', count: hidden) if hidden.positive?
    shown.join(' ').presence
  end
end
