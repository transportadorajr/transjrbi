module FreightExpensesHelper
  def freight_expenses_menu(freight_expense)
    menus = []

    menus << freight_expense_transport_document_menu(freight_expense) if can?(:read, :transport_documents)

    menus
  end

  def freight_expense_transport_document(transport_document)
    return transport_document.number unless can?(:read, :transport_documents)

    link_to transport_document.number, transport_document_return_path(transport_document), class: 'fw-semibold text-decoration-none'
  end

  def freight_expense_detail(freight_expense)
    return freight_expense_tonnage_rate(freight_expense.tonnage_rate) if freight_expense.tonnage?
    return freight_expense_insurance(freight_expense) if freight_expense.insurance?
    return t('freight_expenses.tarp_lining_detail') if freight_expense.tarp_lining?
    return freight_expense_truck_group(freight_expense.truck_group) if freight_expense.fuel?
    return t('freight_expenses.advance_icms_detail') if freight_expense.advance_icms?
    return t('freight_expenses.third_party_freight_detail') if freight_expense.third_party_freight?
    return t('freight_expenses.employer_inss_detail') if freight_expense.employer_inss?
    return freight_expense_anticipation_rate(freight_expense.anticipation_rate) if freight_expense.anticipation?

    freight_expense_rule(freight_expense)
  end

  def freight_expense_rule(freight_expense)
    rule = freight_expense.commission_rule
    return t('tax.blank') unless rule
    return rule.name unless can?(:read, :commission_rules)

    link_to rule.name, commission_rule_path(rule), class: 'text-decoration-none'
  end

  def freight_expense_truck_group(truck_group)
    return t('tax.blank') unless truck_group
    return truck_group.name unless can?(:read, :truck_groups)

    link_to truck_group.name, truck_group_path(truck_group), class: 'text-decoration-none'
  end

  def freight_expense_tonnage_rate(tonnage_rate)
    return t('tax.blank') unless tonnage_rate
    return tonnage_rate_label(tonnage_rate) unless can?(:read, :tonnage_rates)

    link_to tonnage_rate_label(tonnage_rate), tonnage_rate_path(tonnage_rate), class: 'text-decoration-none'
  end

  def freight_expense_insurance_rate(insurance_rate)
    return t('tax.blank') unless insurance_rate
    return insurance_rate_label(insurance_rate) unless can?(:read, :insurance_rates)

    link_to insurance_rate_label(insurance_rate), insurance_rate_path(insurance_rate), class: 'text-decoration-none'
  end

  def freight_expense_anticipation_rate(anticipation_rate)
    return t('tax.blank') unless anticipation_rate
    return anticipation_rate_label(anticipation_rate) unless can?(:read, :anticipation_rates)

    link_to anticipation_rate_label(anticipation_rate), anticipation_rate_path(anticipation_rate), class: 'text-decoration-none'
  end

  def freight_expense_insurance(freight_expense)
    return freight_expense_national_insurance_detail(freight_expense) unless freight_expense.export_insurance?

    rate = freight_expense_insurance_rate(freight_expense.insurance_rate)
    international = tax_money(freight_expense.international_insurance)
    iof = tax_money(freight_expense.iof)
    return t('freight_expenses.insurance_detail_html', rate:, international:, iof:) unless freight_expense.national_iof?

    t('freight_expenses.insurance_with_national_iof_detail_html', rate:, international:, iof:,
                                                                  national_iof: tax_money(freight_expense.national_iof))
  end

  def freight_expense_national_insurance_detail(freight_expense)
    rate = freight_expense_insurance_rate(freight_expense.insurance_rate)
    return rate unless freight_expense.national_iof?

    t('freight_expenses.national_iof_detail_html', rate:, iof_percentage: insurance_percentage(freight_expense.national_iof_percentage),
                                                   iof: tax_money(freight_expense.national_iof))
  end

  def freight_expense_base(freight_expense)
    return tonnage_weight(freight_expense.weight_tons) if freight_expense.tonnage?
    return t('tax.blank') if freight_expense.tarp_lining?

    tax_money(freight_expense.base)
  end

  def freight_expense_icms(freight_expense)
    return t('tax.blank') unless freight_expense.commission?

    tax_money(freight_expense.icms)
  end

  def freight_expense_rate(freight_expense)
    return tonnage_rate_per_ton(freight_expense.rate) if freight_expense.tonnage?
    return insurance_percentage(freight_expense.percentage) if freight_expense.insurance?
    return anticipation_percentage(freight_expense.anticipation_percentage) if freight_expense.anticipation?
    return truck_group_fuel_percentage(freight_expense.percentage) if freight_expense.fuel?
    return t('tax.blank') if freight_expense.advance_icms? || freight_expense.third_party_freight? || freight_expense.employer_inss?
    return t('freight_expenses.per_transport_document', rate: tax_money(freight_expense.rate)) if freight_expense.tarp_lining?

    commission_percentage(freight_expense.percentage)
  end

  def freight_expense_recalculate_button
    return unless can?(:update, :commission_rules)

    button_to recalculate_freight_expenses_path, class: 'btn btn-outline-primary btn-round', form_class: 'd-inline-block',
                                                 data: { turbo_confirm: t('freight_expenses.index.confirm_recalculate') } do
      concat icon(:'arrow-repeat', class: 'me-2')
      concat t('freight_expenses.index.recalculate')
    end
  end

  def freight_expense_unmatched_alert(transport_documents)
    return if transport_documents.none?

    render 'freight_expenses/unmatched_alert', transport_documents:
  end

  def freight_expense_missing_weight_alert(transport_documents)
    return if transport_documents.none?

    render 'freight_expenses/missing_weight_alert', transport_documents:
  end

  def freight_expense_outdated_alert(tonnage_rates)
    return if tonnage_rates.none?

    render 'freight_expenses/outdated_alert', tonnage_rates:
  end

  def freight_expense_missing_insurance_rate_alert(insurance_rate)
    return if insurance_rate

    render 'freight_expenses/missing_insurance_rate_alert'
  end

  def net_freight_card(net_freight, id:)
    return if net_freight.nil?

    render 'freight_expenses/net_freight', net_freight:, id:
  end

  def net_freight_complements(net_freight)
    rows = []
    rows << net_freight_row(:complement_credit, net_freight.complement_credit, 'text-success') if net_freight.complement_credit.positive?
    rows << net_freight_row(:complement_transfer, net_freight.complement_transfer, 'text-danger') if net_freight.complement_transfer.positive?

    safe_join(rows)
  end

  def freight_expenses_pdf_report(freight_expenses, amount_total)
    PdfReport.new(
      title: t('freight_expenses.index.pdf.header'),
      columns: freight_expenses_pdf_columns,
      rows: freight_expenses.map do |freight_expense|
        [freight_expense_transport_document(freight_expense.transport_document), tax_time(freight_expense.transport_document.issued_at),
         tax_value(freight_expense.transport_document.taker_name), freight_expense.kind_type_name, freight_expense_detail(freight_expense),
         freight_expense_base(freight_expense), freight_expense_rate(freight_expense), tax_money(freight_expense.amount)]
      end,
      totals: [t('freight_expenses.index.pdf.total'), '', '', '', '', '', '', tax_money(amount_total)],
    )
  end

  def freight_expenses_pdf_columns
    [pdf_column(FreightExpense.human_attribute_name(:transport_document)), pdf_column(Atua::TransportDocument.human_attribute_name(:issued_at)),
     pdf_column(Atua::TransportDocument.human_attribute_name(:taker), '2fr'), pdf_column(FreightExpense.human_attribute_name(:kind_type), '1.5fr'),
     pdf_column(FreightExpense.human_attribute_name(:detail), '2fr'), pdf_column(FreightExpense.human_attribute_name(:base), align: :right),
     pdf_column(FreightExpense.human_attribute_name(:rate), align: :right), pdf_column(FreightExpense.human_attribute_name(:amount), align: :right)]
  end

  private

  def net_freight_row(name, amount, color)
    safe_join([content_tag(:dt, t(name, scope: 'freight_expenses.net_freight'), class: 'col-12 col-md-6'),
               content_tag(:dd, tax_money(amount), class: "col-12 col-md-6 text-md-end #{color}")])
  end

  def freight_expense_transport_document_menu(freight_expense)
    Menu.new(name: :show, record: freight_expense.transport_document,
             url: transport_document_return_path(freight_expense.transport_document), icon: :eye)
  end
end
