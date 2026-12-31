module CargoShipmentPdfHelper
  def cargo_shipment_pdf_button(cargo_shipment)
    return if cargo_shipment.canceled?

    link_to cargo_shipment_path(cargo_shipment, format: :pdf), class: 'btn btn-outline-danger btn-round', target: '_blank', rel: 'noopener',
                                                               title: t('cargo_shipments.show.loading_order') do
      safe_join([icon(:'file-earmark-pdf', class: 'me-md-2'),
                 content_tag(:span, t('cargo_shipments.show.loading_order'), class: 'd-none d-md-inline')])
    end
  end

  def cargo_shipment_pdf_header(cargo_shipment)
    tenant = cargo_shipment.tenant
    order_number = cargo_shipment.order_number

    typst_document_header(
      title: t('cargo_shipments.show.pdf.header', company: tenant.trade_name),
      subtitle: (t('cargo_shipments.show.pdf.order_number', number: order_number) if order_number.present?),
      company: tenant.name, document: t('cargo_shipments.show.pdf.legal_id', number: tenant.legal_id)
    )
  end

  def cargo_shipment_pdf_highlights(cargo_shipment)
    [
      pdf_highlight(CargoShipment.human_attribute_name(:loading_on), l(cargo_shipment.loading_on)),
      pdf_highlight(CargoShipment.human_attribute_name(:delivery), tax_value(cargo_shipment_delivery(cargo_shipment))),
      pdf_highlight(CargoShipment.human_attribute_name(:weight_tons), tax_value(cargo_shipment_weight(cargo_shipment))),
      pdf_highlight(CargoShipment.human_attribute_name(:prioritized), cargo_shipment_priority_label(cargo_shipment)),
    ]
  end

  def cargo_shipment_pdf_customer_fields(cargo_shipment)
    [
      [CargoShipment.human_attribute_name(:customer_name), cargo_shipment.customer_name],
      [CargoShipment.human_attribute_name(:customer_document), tax_value(cargo_shipment_customer_document(cargo_shipment))],
    ]
  end

  def cargo_shipment_pdf_pickup_fields(cargo_shipment)
    [
      [CargoShipment.human_attribute_name(:sender_name), tax_value(cargo_shipment.sender_name)],
      [CargoShipment.human_attribute_name(:origin_city), cargo_shipment_origin(cargo_shipment)],
    ]
  end

  def cargo_shipment_pdf_delivery_fields(cargo_shipment)
    [
      [CargoShipment.human_attribute_name(:recipient_name), tax_value(cargo_shipment.recipient_name)],
      [CargoShipment.human_attribute_name(:destination), cargo_shipment_destination(cargo_shipment)],
      [CargoShipment.human_attribute_name(:unloading_contact), tax_value(cargo_shipment_unloading_contact(cargo_shipment))],
    ]
  end

  def cargo_shipment_pdf_driver_fields(cargo_shipment)
    employee = cargo_shipment.employee

    [
      [CargoShipment.human_attribute_name(:employee), employee&.name],
      [Employee.human_attribute_name(:legal_id), (employee_legal_id(employee) if employee&.legal_id.present?)],
    ]
  end

  def cargo_shipment_pdf_third_party_fields(cargo_shipment)
    return [] if cargo_shipment.employee || cargo_shipment.forwarding_note.blank?

    [[t('cargo_shipments.show.pdf.third_party'), cargo_shipment.forwarding_note]]
  end

  def cargo_shipment_pdf_vehicle_fields(cargo_shipment)
    [
      [t('cargo_shipments.show.pdf.tractor_plate'), cargo_shipment.plate],
      [t('cargo_shipments.show.pdf.trailer_plate'), cargo_shipment.trailer_plate],
      [CargoShipment.human_attribute_name(:axles), tax_value(cargo_shipment_axles(cargo_shipment))],
      [CargoShipment.human_attribute_name(:body_type), tax_value(cargo_shipment_body_type(cargo_shipment))],
    ]
  end

  def cargo_shipment_pdf_checking_fields
    %i[arrived_at left_at loaded_weight invoice_number].map { |name| [t(name, scope: 'cargo_shipments.show.pdf.checking_fields'), nil] }
  end

  def cargo_shipment_pdf_signatures(cargo_shipment)
    [
      [t('cargo_shipments.show.pdf.signatures.driver'), cargo_shipment.employee&.name],
      [t('cargo_shipments.show.pdf.signatures.loading'), nil],
      [t('cargo_shipments.show.pdf.signatures.company'), nil],
    ]
  end
end
