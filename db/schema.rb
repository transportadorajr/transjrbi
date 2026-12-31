# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_31_204217) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"
  enable_extension "unaccent"

  # Custom types defined in this database.
  # Note that some types may not work with other database engines. Be careful if changing database.
  create_enum "admin_http_request_integration_type", ["atua", "tomtom", "gerensat", "whatsapp", "evolution", "open_ai"]
  create_enum "atua_customer_country_type", ["argentina", "paraguay", "uruguay", "chile", "bolivia", "other", "united_states", "italy"]
  create_enum "atua_device_registration_status_type", ["code_sent", "confirmed", "failed"]
  create_enum "atua_import_error_type", ["configuration", "authentication", "device_verification", "session", "download", "spreadsheet", "layout", "conversion", "unexpected"]
  create_enum "atua_import_report_type", ["transport_documents", "manifests", "expenses", "customers", "vehicles", "fleet_vehicles", "toll_vouchers", "disagreed_transport_documents"]
  create_enum "atua_import_source_type", ["mock", "production", "upload"]
  create_enum "atua_import_status_type", ["pending", "running", "succeeded", "failed"]
  create_enum "atua_transport_document_cargo_destination_type", ["national", "export", "import"]
  create_enum "cargo_shipment_body_type", ["sider", "low_side"]
  create_enum "cargo_shipment_change_reason_type", ["customer_request", "no_vehicle", "board_request", "driver_request", "logistics_adjustment", "mechanical_problem", "previous_unloading_delay", "appointment_change", "scheduling_error", "other"]
  create_enum "cargo_shipment_freight_rate_type", ["per_ton", "full"]
  create_enum "cargo_shipment_vehicle_type", ["sider", "sider_low_side", "fourth_axle_low_side", "rodotrem", "ls"]
  create_enum "commission_rule_base_type", ["freight", "freight_without_icms"]
  create_enum "commission_rule_destination_type", ["national", "foreign"]
  create_enum "copilot_contact_profile_type", ["driver", "administrative"]
  create_enum "disciplinary_action_kind_type", ["verbal_warning", "written_warning", "suspension"]
  create_enum "emergency_contact_relationship_type", ["spouse", "partner", "fiance", "mother", "father", "child", "sibling", "godparent", "other"]
  create_enum "employee_company_type", ["transjr", "mme", "mm_espinola"]
  create_enum "employee_gender_type", ["female", "male"]
  create_enum "employee_work_schedule_type", ["five_two", "not_scheduled"]
  create_enum "empty_leg_review_decision_type", ["confirmed", "disregarded"]
  create_enum "empty_leg_status_type", ["calculated", "unlocated", "unrouted"]
  create_enum "evolution_account_connection_status_type", ["connecting", "open", "closed"]
  create_enum "evolution_instance_mode_type", ["copilot", "team"]
  create_enum "export_shipment_product_type", ["wire_rod", "coil", "rebar", "palletized_wire", "angle_bar"]
  create_enum "export_shipment_recipient_type", ["acindar_tablada", "acindar_mercedes", "ferrosider", "aceros_py", "ferropar_py"]
  create_enum "export_shipment_sender_type", ["arcelor", "usiminas"]
  create_enum "freight_expense_kind_type", ["commission", "tonnage", "insurance", "tarp_lining", "fuel", "advance_icms", "third_party_freight", "anticipation", "employer_inss"]
  create_enum "freight_split_rule_rate_target_type", ["international", "fleet"]
  create_enum "holiday_kind_type", ["holiday", "bridge_day", "optional"]
  create_enum "holiday_scope_type", ["national", "state", "municipal"]
  create_enum "job_position_area_type", ["driver", "mechanic", "administrative", "third_party_driver"]
  create_enum "location_precision_type", ["address", "city"]
  create_enum "maintenance_order_affected_system_type", ["engine", "cooling", "fuel", "clutch", "transmission", "axles", "brakes", "suspension", "steering", "tires", "electrical", "pneumatic", "cab_body", "implement", "lubrication", "other"]
  create_enum "maintenance_order_equipment_type", ["truck_tractor", "trailer", "b_train", "road_train", "rigid_truck", "light_vehicle", "other"]
  create_enum "maintenance_order_execution_place_type", ["internal_workshop", "third_party", "on_route"]
  create_enum "maintenance_order_maintenance_type", ["preventive", "corrective", "roadside", "inspection", "improvement"]
  create_enum "maintenance_order_part_source_type", ["stock", "purchase"]
  create_enum "maintenance_order_priority_type", ["high", "medium", "low"]
  create_enum "maintenance_order_release_test_type", ["road_test", "yard_test", "not_applicable"]
  create_enum "maintenance_order_signature_signer_role_type", ["supervisor", "mechanic"]
  create_enum "maintenance_order_status_type", ["open", "in_progress", "waiting_parts", "finished", "cancelled"]
  create_enum "maintenance_part_movement_type", ["entry", "exit", "adjustment"]
  create_enum "revenue_goal_target_type", ["company", "vehicle", "customer_group", "region", "driver", "trailer", "truck_group"]
  create_enum "revenue_projection_day_type", ["regular", "weekday_holiday", "saturday_holiday", "bridge_day", "optional_day", "month_end", "year_end_break"]
  create_enum "revenue_projection_factor_type", ["weekday_holiday", "saturday_holiday", "bridge_day", "optional_day", "month_end", "weekday_bias", "year_end_break"]
  create_enum "revenue_projection_period_type", ["month", "week"]
  create_enum "risk_assessment_provider_type", ["apisul", "opentech"]
  create_enum "risk_assessment_status_type", ["recommended", "not_recommended", "in_progress"]
  create_enum "time_card_day_status_type", ["worked", "absence", "day_off", "holiday", "medical_certificate", "unrecorded"]
  create_enum "user_type", ["owner", "admin", "operator", "tv"]
  create_enum "vehicle_component_change_component_type", ["oil", "battery", "arla_filter"]
  create_enum "vehicle_stop_kind_type", ["loading", "unloading"]
  create_enum "vehicle_stop_precision_type", ["address", "city"]
  create_enum "vehicle_stop_source_type", ["tracker", "manual"]
  create_enum "weekday_type", ["monday", "tuesday", "wednesday", "thursday", "friday", "saturday"]
  create_enum "whatsapp_message_direction_type", ["received", "sent"]
  create_enum "whatsapp_message_origin_type", ["system", "device"]
  create_enum "whatsapp_message_provider_type", ["river_whatsapp", "evolution"]
  create_enum "whatsapp_message_status_type", ["pending", "sent", "failed", "unknown"]
  create_enum "work_schedule_day_kind_type", ["day_off", "leave"]
  create_enum "work_schedule_day_leave_reason_type", ["medical_appointment", "medical_certificate"]
  create_enum "workshop_employee_role_type", ["mechanic", "supervisor"]

  create_table "accesses", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.bigint "resource_id", null: false
    t.bigint "tenant_id", null: false
    t.boolean "reads", default: false, null: false
    t.boolean "creates", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["resource_id"], name: "index_accesses_on_resource_id"
    t.index ["tenant_id"], name: "index_accesses_on_tenant_id"
    t.index ["user_id", "resource_id"], name: "index_accesses_on_user_id_and_resource_id", unique: true
    t.index ["user_id"], name: "index_accesses_on_user_id"
  end

  create_table "active_storage_attachments", force: :cascade do |t|
    t.string "name", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type"
    t.text "metadata"
    t.string "service_name", null: false
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.datetime "created_at", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "admin_http_requests", force: :cascade do |t|
    t.enum "integration_type", null: false, enum_type: "admin_http_request_integration_type"
    t.bigint "tenant_id"
    t.bigint "atua_import_id"
    t.uuid "trace_id", null: false
    t.integer "attempt", default: 1, null: false
    t.string "http_method", null: false
    t.text "url", null: false
    t.jsonb "request_headers", default: {}, null: false
    t.text "request_body"
    t.integer "status_code"
    t.string "status_message"
    t.jsonb "response_headers", default: {}, null: false
    t.text "response_body"
    t.string "response_content_type"
    t.bigint "response_size"
    t.boolean "response_binary", default: false, null: false
    t.boolean "response_truncated", default: false, null: false
    t.integer "duration_ms"
    t.string "error_class"
    t.text "error_message"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["atua_import_id"], name: "index_admin_http_requests_on_atua_import_id"
    t.index ["created_at"], name: "index_admin_http_requests_on_created_at"
    t.index ["integration_type"], name: "index_admin_http_requests_on_integration_type"
    t.index ["status_code"], name: "index_admin_http_requests_on_status_code"
    t.index ["tenant_id"], name: "index_admin_http_requests_on_tenant_id"
    t.index ["trace_id"], name: "index_admin_http_requests_on_trace_id"
  end

  create_table "admin_ip_blocks", force: :cascade do |t|
    t.cidr "ip_range", null: false
    t.inet "last_ip", null: false
    t.integer "requests_count", default: 0, null: false
    t.integer "blocks_count", default: 1, null: false
    t.datetime "blocked_until", null: false
    t.datetime "unblocked_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["blocked_until"], name: "index_admin_ip_blocks_on_blocked_until"
    t.index ["ip_range"], name: "index_admin_ip_blocks_on_ip_range", unique: true
  end

  create_table "admin_sessions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "token", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "last_active_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["token"], name: "index_admin_sessions_on_token", unique: true
    t.index ["user_id"], name: "index_admin_sessions_on_user_id"
  end

  create_table "admin_users", force: :cascade do |t|
    t.string "name", null: false
    t.string "email", null: false
    t.string "password_digest", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_admin_users_on_email", unique: true
  end

  create_table "anticipation_rates", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "customer_group_id", null: false
    t.date "valid_from", null: false
    t.decimal "percentage", precision: 8, scale: 5, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["customer_group_id"], name: "index_anticipation_rates_on_customer_group_id"
    t.index ["tenant_id", "customer_group_id", "valid_from"], name: "index_anticipation_rates_on_validity", unique: true
  end

  create_table "atua_accounts", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.string "url"
    t.string "username"
    t.text "password"
    t.text "device_cookie"
    t.text "device_hash"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "mailbox_address"
    t.text "mailbox_password"
    t.string "mailbox_sender"
    t.index ["tenant_id"], name: "index_atua_accounts_on_tenant_id", unique: true
  end

  create_table "atua_customers", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "atua_import_id"
    t.bigint "code", null: false
    t.string "name"
    t.string "trade_name"
    t.string "document"
    t.string "document_digits"
    t.string "person_kind"
    t.string "state_registration"
    t.string "street"
    t.string "complement"
    t.string "district"
    t.string "zip_code"
    t.bigint "city_code"
    t.string "city"
    t.bigint "state_code"
    t.string "state"
    t.string "phone"
    t.string "emails", default: [], null: false, array: true
    t.string "activity"
    t.string "payment_method"
    t.string "payment_term"
    t.date "registered_on"
    t.date "last_billed_on"
    t.date "updated_month_on"
    t.string "status"
    t.datetime "whatsapp_at"
    t.datetime "exporter_at"
    t.datetime "simples_optant_at"
    t.jsonb "raw_data", default: {}, null: false
    t.datetime "imported_at", null: false
    t.datetime "removed_from_atua_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "customer_group_id"
    t.enum "country_type", enum_type: "atua_customer_country_type"
    t.datetime "country_edited_at"
    t.datetime "customer_group_edited_at"
    t.index ["atua_import_id"], name: "index_atua_customers_on_atua_import_id"
    t.index ["customer_group_id"], name: "index_atua_customers_on_customer_group_id"
    t.index ["tenant_id", "code"], name: "index_atua_customers_on_tenant_id_and_code", unique: true
    t.index ["tenant_id", "document_digits"], name: "index_atua_customers_on_tenant_id_and_document_digits"
    t.index ["tenant_id", "status"], name: "index_atua_customers_on_tenant_id_and_status"
  end

  create_table "atua_device_registrations", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.enum "status_type", default: "code_sent", null: false, enum_type: "atua_device_registration_status_type"
    t.string "masked_email"
    t.text "session_state"
    t.datetime "expires_at", null: false
    t.datetime "confirmed_at"
    t.text "error_message"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["tenant_id"], name: "index_atua_device_registrations_on_tenant_id"
  end

  create_table "atua_expense_allocations", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "expense_id", null: false
    t.bigint "transport_document_id", null: false
    t.bigint "amount_cents", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["expense_id", "transport_document_id"], name: "idx_on_expense_id_transport_document_id_0193e96224", unique: true
    t.index ["tenant_id"], name: "index_atua_expense_allocations_on_tenant_id"
    t.index ["transport_document_id"], name: "index_atua_expense_allocations_on_transport_document_id"
  end

  create_table "atua_expenses", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "atua_import_id"
    t.bigint "code", null: false
    t.datetime "posted_at"
    t.date "posted_on"
    t.date "document_on"
    t.date "accounting_on"
    t.date "settled_on"
    t.bigint "movement_code"
    t.date "movement_on"
    t.bigint "payee_code"
    t.string "payee_name"
    t.string "payee_document"
    t.string "payee_document_digits"
    t.bigint "history_code"
    t.string "history_name"
    t.string "cash_account_name"
    t.bigint "branch_code"
    t.string "branch_name"
    t.string "headquarters_name"
    t.string "trip_expense_kind"
    t.string "spending_kind"
    t.string "document_model"
    t.string "document_number"
    t.string "document_series"
    t.string "document_key"
    t.string "description"
    t.string "accounting_account"
    t.string "accounting_classification"
    t.bigint "amount_cents"
    t.bigint "discount_cents"
    t.bigint "total_cents"
    t.bigint "net_amount_cents"
    t.bigint "pis_credit_cents"
    t.bigint "cofins_credit_cents"
    t.bigint "withholdings_cents"
    t.bigint "paid_cents"
    t.bigint "icms_cents"
    t.bigint "icms_credit_cents"
    t.decimal "icms_credit_percentage", precision: 7, scale: 4
    t.string "plate"
    t.string "vehicle_model"
    t.string "trip_number"
    t.date "trip_departure_on"
    t.date "trip_arrival_on"
    t.bigint "trip_driver_code"
    t.string "trip_driver_name"
    t.bigint "transport_document_code"
    t.string "transport_document_number"
    t.integer "transport_document_series"
    t.integer "apportionment_count"
    t.integer "installment_count"
    t.datetime "attachment_at"
    t.jsonb "raw_data", default: [], null: false
    t.datetime "imported_at", null: false
    t.datetime "removed_from_atua_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "cost_object_type"
    t.bigint "cost_object_id"
    t.text "observation"
    t.bigint "transport_document_codes", default: [], null: false, array: true
    t.integer "odometer_km"
    t.index ["atua_import_id"], name: "index_atua_expenses_on_atua_import_id"
    t.index ["cost_object_type", "cost_object_id"], name: "index_atua_expenses_on_cost_object"
    t.index ["tenant_id", "code"], name: "index_atua_expenses_on_tenant_id_and_code", unique: true
    t.index ["tenant_id", "headquarters_name"], name: "index_atua_expenses_on_tenant_id_and_headquarters_name"
    t.index ["tenant_id", "history_code"], name: "index_atua_expenses_on_tenant_id_and_history_code"
    t.index ["tenant_id", "payee_code"], name: "index_atua_expenses_on_tenant_id_and_payee_code"
    t.index ["tenant_id", "plate"], name: "index_atua_expenses_on_tenant_id_and_plate"
    t.index ["tenant_id", "posted_on"], name: "index_atua_expenses_on_tenant_id_and_posted_on"
    t.index ["tenant_id", "transport_document_code"], name: "index_atua_expenses_on_tenant_id_and_transport_document_code"
    t.index ["tenant_id", "trip_number"], name: "index_atua_expenses_on_tenant_id_and_trip_number"
  end

  create_table "atua_imports", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.enum "report_type", null: false, enum_type: "atua_import_report_type"
    t.enum "status_type", default: "pending", null: false, enum_type: "atua_import_status_type"
    t.date "start_date"
    t.date "end_date"
    t.datetime "started_at"
    t.datetime "finished_at"
    t.integer "rows_read", default: 0, null: false
    t.integer "inserted_count", default: 0, null: false
    t.integer "updated_count", default: 0, null: false
    t.integer "removed_count", default: 0, null: false
    t.text "error_message"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "warning_message"
    t.enum "error_type", enum_type: "atua_import_error_type"
    t.enum "source_type", enum_type: "atua_import_source_type"
    t.index ["status_type"], name: "index_atua_imports_on_status_type"
    t.index ["tenant_id", "report_type", "created_at"], name: "index_atua_imports_on_tenant_id_and_report_type_and_created_at"
    t.index ["tenant_id", "report_type", "finished_at"], name: "idx_on_tenant_id_report_type_finished_at_81434a2c5a"
  end

  create_table "atua_manifest_documents", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "atua_import_id"
    t.bigint "manifest_code", null: false
    t.string "branch_name"
    t.string "transport_document_number", null: false
    t.integer "transport_document_series"
    t.string "goods_invoice_numbers", default: [], null: false, array: true
    t.bigint "goods_value_cents"
    t.decimal "weight_kg", precision: 14, scale: 2
    t.decimal "weight_tons", precision: 14, scale: 3
    t.bigint "freight_cents"
    t.string "freight_payment"
    t.string "sender_name"
    t.string "recipient_name"
    t.string "origin_agency_name"
    t.string "origin_state"
    t.string "origin_city"
    t.string "destination_state"
    t.string "destination_city"
    t.decimal "calculated_distance_km", precision: 14, scale: 2
    t.decimal "document_distance_km", precision: 14, scale: 2
    t.jsonb "raw_data", default: {}, null: false
    t.datetime "imported_at", null: false
    t.datetime "removed_from_atua_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["atua_import_id"], name: "index_atua_manifest_documents_on_atua_import_id"
    t.index ["tenant_id", "manifest_code", "transport_document_number", "transport_document_series"], name: "index_atua_manifest_documents_on_source_key", unique: true, nulls_not_distinct: true
    t.index ["tenant_id", "transport_document_number", "transport_document_series", "branch_name"], name: "index_atua_manifest_documents_on_transport_document"
  end

  create_table "atua_manifests", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "atua_import_id"
    t.bigint "code", null: false
    t.integer "model"
    t.string "number", null: false
    t.integer "series"
    t.string "branch_name"
    t.string "company_state"
    t.string "company_city"
    t.date "issued_on"
    t.date "departure_on"
    t.datetime "trip_started_at"
    t.datetime "closed_at"
    t.text "notes"
    t.string "plate"
    t.string "access_key"
    t.bigint "goods_value_cents"
    t.string "status"
    t.jsonb "raw_data", default: {}, null: false
    t.datetime "imported_at", null: false
    t.datetime "removed_from_atua_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "empty_leg_disregarded_at"
    t.bigint "empty_leg_disregarded_by_id"
    t.index ["atua_import_id"], name: "index_atua_manifests_on_atua_import_id"
    t.index ["empty_leg_disregarded_by_id"], name: "index_atua_manifests_on_empty_leg_disregarded_by_id"
    t.index ["tenant_id", "code"], name: "index_atua_manifests_on_tenant_id_and_code", unique: true
    t.index ["tenant_id", "departure_on"], name: "index_atua_manifests_on_tenant_id_and_departure_on"
    t.index ["tenant_id", "issued_on"], name: "index_atua_manifests_on_tenant_id_and_issued_on"
    t.index ["tenant_id", "number", "branch_name"], name: "index_atua_manifests_on_tenant_id_and_number_and_branch_name"
    t.index ["tenant_id", "plate"], name: "index_atua_manifests_on_tenant_id_and_plate"
    t.index ["tenant_id", "status"], name: "index_atua_manifests_on_tenant_id_and_status"
  end

  create_table "atua_sessions", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.string "base_url", null: false
    t.string "username", null: false
    t.text "cookies", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["tenant_id"], name: "index_atua_sessions_on_tenant_id", unique: true
  end

  create_table "atua_toll_vouchers", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "atua_import_id"
    t.string "code", null: false
    t.string "transport_document_number", null: false
    t.string "document_kind"
    t.string "order_number"
    t.date "ordered_on"
    t.date "issued_on"
    t.datetime "posted_at"
    t.date "canceled_on"
    t.string "plate"
    t.bigint "branch_code"
    t.string "branch_name"
    t.bigint "issuer_code"
    t.string "issuer_name"
    t.string "driver_name"
    t.string "payer_name"
    t.string "payer_document"
    t.string "payer_document_digits"
    t.integer "axles"
    t.bigint "toll_cents"
    t.bigint "charged_toll_cents"
    t.bigint "advance_cents"
    t.bigint "admin_fee_cents"
    t.bigint "total_cents"
    t.jsonb "raw_data", default: {}, null: false
    t.datetime "imported_at", null: false
    t.datetime "removed_from_atua_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["atua_import_id"], name: "index_atua_toll_vouchers_on_atua_import_id"
    t.index ["tenant_id", "code"], name: "index_atua_toll_vouchers_on_tenant_id_and_code", unique: true
    t.index ["tenant_id", "issued_on"], name: "index_atua_toll_vouchers_on_tenant_id_and_issued_on"
    t.index ["tenant_id", "transport_document_number", "branch_code"], name: "idx_on_tenant_id_transport_document_number_branch_c_7fe7b70ba2"
  end

  create_table "atua_transport_document_manifests", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "atua_import_id"
    t.bigint "transport_document_code", null: false
    t.string "manifest_number", null: false
    t.string "branch_name"
    t.jsonb "raw_data", default: {}, null: false
    t.datetime "imported_at", null: false
    t.datetime "removed_from_atua_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["atua_import_id"], name: "index_atua_transport_document_manifests_on_atua_import_id"
    t.index ["tenant_id", "manifest_number", "branch_name"], name: "index_atua_transport_document_manifests_on_manifest"
    t.index ["tenant_id", "transport_document_code", "manifest_number"], name: "index_atua_transport_document_manifests_on_source_key", unique: true
  end

  create_table "atua_transport_documents", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "atua_import_id"
    t.bigint "code", null: false
    t.string "number", null: false
    t.integer "series"
    t.string "document_kind"
    t.string "issue_kind"
    t.string "service_kind"
    t.integer "cfop"
    t.string "cte_status"
    t.string "access_key"
    t.datetime "issued_at"
    t.date "posted_on"
    t.date "arrival_on"
    t.datetime "canceled_at"
    t.string "cancellation_reason"
    t.bigint "branch_code"
    t.string "branch_name"
    t.bigint "headquarters_code"
    t.string "headquarters_name"
    t.bigint "agency_code"
    t.string "agency_name"
    t.string "origin_city"
    t.string "origin_state"
    t.bigint "origin_city_code"
    t.string "destination_city"
    t.string "destination_state"
    t.bigint "destination_city_code"
    t.bigint "sender_code"
    t.string "sender_name"
    t.string "sender_document"
    t.string "sender_document_digits"
    t.bigint "recipient_code"
    t.string "recipient_name"
    t.string "recipient_document"
    t.string "recipient_document_digits"
    t.bigint "payer_code"
    t.string "payer_name"
    t.string "payer_document"
    t.string "payer_document_digits"
    t.bigint "taker_code"
    t.string "taker_name"
    t.bigint "consignee_code"
    t.string "consignee_name"
    t.string "consignee_document"
    t.string "consignee_document_digits"
    t.bigint "driver_code"
    t.string "driver_name"
    t.string "driver_document"
    t.string "driver_document_digits"
    t.bigint "vehicle_code"
    t.string "plate"
    t.string "trailer_plate"
    t.integer "axles"
    t.string "vehicle_ownership"
    t.decimal "weight_tons", precision: 14, scale: 3
    t.decimal "weight_kg", precision: 14, scale: 2
    t.decimal "product_quantity", precision: 14, scale: 3
    t.string "product_name"
    t.string "ncm"
    t.bigint "goods_value_cents"
    t.string "goods_invoice_numbers", default: [], null: false, array: true
    t.string "goods_invoice_keys", default: [], null: false, array: true
    t.string "complemented_number"
    t.string "manifest_numbers", default: [], null: false, array: true
    t.string "ciot"
    t.string "operational_unit"
    t.string "route"
    t.string "shipment_number"
    t.string "billing_number"
    t.datetime "charged_at"
    t.datetime "nfse_pending_at"
    t.bigint "freight_cents"
    t.bigint "weight_freight_cents"
    t.bigint "value_freight_cents"
    t.bigint "ad_valorem_cents"
    t.bigint "other_charges_cents"
    t.bigint "toll_cents"
    t.bigint "icms_base_cents"
    t.bigint "icms_cents"
    t.bigint "icms_st_cents"
    t.bigint "federal_tax_cents"
    t.bigint "ibs_cents"
    t.bigint "cbs_cents"
    t.bigint "result_cents"
    t.bigint "driver_freight_cents"
    t.bigint "advance_cents"
    t.bigint "commission_cents"
    t.bigint "insurance_cents"
    t.bigint "cost_cents"
    t.decimal "result_margin_percentage", precision: 12, scale: 4
    t.decimal "distance_km", precision: 14, scale: 2
    t.jsonb "raw_data", default: {}, null: false
    t.datetime "imported_at", null: false
    t.datetime "removed_from_atua_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.date "due_dates", default: [], null: false, array: true
    t.bigint "origin_macro_region_id"
    t.integer "issuer_code"
    t.string "issuer_name"
    t.bigint "complemented_transport_document_id"
    t.bigint "product_group_id"
    t.boolean "vehicle_sale", default: false, null: false
    t.enum "cargo_destination_type", enum_type: "atua_transport_document_cargo_destination_type"
    t.decimal "original_distance_km", precision: 14, scale: 2
    t.datetime "distance_adjusted_at"
    t.bigint "route_distance_id"
    t.datetime "distance_edited_at"
    t.datetime "empty_leg_disregarded_at"
    t.bigint "empty_leg_disregarded_by_id"
    t.datetime "disagreed_at"
    t.datetime "fiscally_canceled_at"
    t.string "fiscal_cancellation_note"
    t.datetime "fiscal_cancellation_recorded_at"
    t.bigint "fiscal_cancellation_recorded_by_id"
    t.string "original_plate"
    t.index ["atua_import_id"], name: "index_atua_transport_documents_on_atua_import_id"
    t.index ["complemented_transport_document_id"], name: "idx_on_complemented_transport_document_id_6691e9e8ef"
    t.index ["empty_leg_disregarded_by_id"], name: "index_atua_transport_documents_on_empty_leg_disregarded_by_id"
    t.index ["fiscal_cancellation_recorded_by_id"], name: "idx_on_fiscal_cancellation_recorded_by_id_f812a095a3"
    t.index ["manifest_numbers"], name: "index_atua_transport_documents_on_manifest_numbers", using: :gin
    t.index ["origin_macro_region_id"], name: "index_atua_transport_documents_on_origin_macro_region_id"
    t.index ["product_group_id"], name: "index_atua_transport_documents_on_product_group_id"
    t.index ["route_distance_id"], name: "index_atua_transport_documents_on_route_distance_id"
    t.index ["tenant_id", "code"], name: "index_atua_transport_documents_on_tenant_id_and_code", unique: true
    t.index ["tenant_id", "consignee_code"], name: "index_atua_transport_documents_on_tenant_id_and_consignee_code"
    t.index ["tenant_id", "cte_status"], name: "index_atua_transport_documents_on_tenant_id_and_cte_status"
    t.index ["tenant_id", "issued_at"], name: "index_atua_transport_documents_on_tenant_id_and_issued_at"
    t.index ["tenant_id", "issuer_code"], name: "index_atua_transport_documents_on_tenant_id_and_issuer_code"
    t.index ["tenant_id", "number", "series", "branch_name"], name: "idx_on_tenant_id_number_series_branch_name_82ba4806a5"
    t.index ["tenant_id", "payer_code"], name: "index_atua_transport_documents_on_tenant_id_and_payer_code"
    t.index ["tenant_id", "plate"], name: "index_atua_transport_documents_on_tenant_id_and_plate"
    t.index ["tenant_id", "posted_on"], name: "index_atua_transport_documents_on_tenant_id_and_posted_on"
    t.index ["tenant_id", "recipient_code"], name: "index_atua_transport_documents_on_tenant_id_and_recipient_code"
    t.index ["tenant_id", "sender_code"], name: "index_atua_transport_documents_on_tenant_id_and_sender_code"
    t.index ["tenant_id", "taker_code"], name: "index_atua_transport_documents_on_tenant_id_and_taker_code"
    t.index ["tenant_id", "trailer_plate"], name: "index_atua_transport_documents_on_tenant_id_and_trailer_plate"
    t.index ["tenant_id", "vehicle_code"], name: "index_atua_transport_documents_on_tenant_id_and_vehicle_code"
    t.index ["tenant_id", "vehicle_sale"], name: "index_atua_transport_documents_on_tenant_id_and_vehicle_sale"
  end

  create_table "atua_vehicles", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "atua_import_id"
    t.bigint "code", null: false
    t.string "plate"
    t.string "category"
    t.string "vehicle_kind"
    t.bigint "vehicle_kind_code"
    t.string "wheelset"
    t.string "body"
    t.bigint "brand_code"
    t.string "brand"
    t.string "model"
    t.integer "manufacture_year"
    t.integer "model_year"
    t.string "renavam"
    t.string "chassis"
    t.string "color"
    t.string "ownership"
    t.bigint "owner_code"
    t.string "owner_name"
    t.string "owner_document"
    t.string "owner_document_digits"
    t.string "antt"
    t.bigint "driver_code"
    t.string "driver_name"
    t.string "driver_document"
    t.string "driver_document_digits"
    t.string "driver_license"
    t.string "risk_status"
    t.date "data_expires_on"
    t.datetime "source_updated_at"
    t.string "status"
    t.bigint "city_code"
    t.string "city"
    t.bigint "state_code"
    t.string "state"
    t.date "registered_month_on"
    t.date "updated_month_on"
    t.datetime "owner_whatsapp_at"
    t.datetime "driver_whatsapp_at"
    t.datetime "high_performance_at"
    t.jsonb "raw_data", default: {}, null: false
    t.datetime "imported_at", null: false
    t.datetime "removed_from_atua_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.integer "odometer_km"
    t.datetime "odometer_updated_at"
    t.index ["atua_import_id"], name: "index_atua_vehicles_on_atua_import_id"
    t.index ["tenant_id", "code"], name: "index_atua_vehicles_on_tenant_id_and_code", unique: true
    t.index ["tenant_id", "owner_code"], name: "index_atua_vehicles_on_tenant_id_and_owner_code"
    t.index ["tenant_id", "plate"], name: "index_atua_vehicles_on_tenant_id_and_plate"
    t.index ["tenant_id", "status"], name: "index_atua_vehicles_on_tenant_id_and_status"
  end

  create_table "cargo_shipment_versions", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.string "item_type", null: false
    t.bigint "item_id", null: false
    t.string "event", null: false
    t.bigint "whodunnit"
    t.string "user_name"
    t.jsonb "object_changes", default: {}, null: false
    t.jsonb "reference_names", default: {}, null: false
    t.datetime "created_at", null: false
    t.enum "change_reason_type", enum_type: "cargo_shipment_change_reason_type"
    t.string "change_reason_note"
    t.index ["item_type", "item_id"], name: "index_cargo_shipment_versions_on_item_type_and_item_id"
    t.index ["tenant_id"], name: "index_cargo_shipment_versions_on_tenant_id"
    t.index ["whodunnit"], name: "index_cargo_shipment_versions_on_whodunnit"
  end

  create_table "cargo_shipments", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.string "customer_name", null: false
    t.bigint "origin_city_id", null: false
    t.string "destination_city"
    t.string "destination_state", null: false
    t.date "loading_on", null: false
    t.decimal "weight_tons", precision: 10, scale: 3
    t.bigint "truck_group_id"
    t.bigint "employee_id"
    t.string "forwarding_note"
    t.text "notes"
    t.datetime "prioritized_at"
    t.datetime "canceled_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "customer_code"
    t.date "delivery_on"
    t.enum "vehicle_type", default: [], null: false, array: true, enum_type: "cargo_shipment_vehicle_type"
    t.string "delivery_time"
    t.string "recipient_name"
    t.string "unloading_contact_name"
    t.string "unloading_contact_phone"
    t.integer "axles", default: [], null: false, array: true
    t.enum "body_type", default: [], null: false, array: true, enum_type: "cargo_shipment_body_type"
    t.enum "freight_rate_type", enum_type: "cargo_shipment_freight_rate_type"
    t.bigint "freight_rate_cents"
    t.bigint "freight_total_cents"
    t.string "plate"
    t.bigint "negotiator_id"
    t.bigint "operator_id"
    t.bigint "created_by_id"
    t.string "order_number"
    t.string "sender_name"
    t.string "trailer_plate"
    t.index ["created_by_id"], name: "index_cargo_shipments_on_created_by_id"
    t.index ["employee_id"], name: "index_cargo_shipments_on_employee_id"
    t.index ["negotiator_id"], name: "index_cargo_shipments_on_negotiator_id"
    t.index ["operator_id"], name: "index_cargo_shipments_on_operator_id"
    t.index ["origin_city_id"], name: "index_cargo_shipments_on_origin_city_id"
    t.index ["tenant_id", "customer_code"], name: "index_cargo_shipments_on_tenant_id_and_customer_code"
    t.index ["tenant_id", "loading_on"], name: "index_cargo_shipments_on_tenant_id_and_loading_on"
    t.index ["tenant_id"], name: "index_cargo_shipments_on_tenant_id"
    t.index ["truck_group_id"], name: "index_cargo_shipments_on_truck_group_id"
  end

  create_table "cities", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "macro_region_id"
    t.string "name", null: false
    t.string "state", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "activated_at", default: -> { "CURRENT_TIMESTAMP" }
    t.datetime "base_at"
    t.index ["macro_region_id"], name: "index_cities_on_macro_region_id"
    t.index ["tenant_id", "state", "name"], name: "index_cities_on_tenant_id_and_state_and_name", unique: true
    t.index ["tenant_id"], name: "index_cities_on_tenant_id"
  end

  create_table "commission_rules", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "customer_group_id", null: false
    t.string "name", null: false
    t.enum "destination_type", null: false, enum_type: "commission_rule_destination_type"
    t.enum "base_type", null: false, enum_type: "commission_rule_base_type"
    t.decimal "percentage", precision: 7, scale: 4, null: false
    t.string "cities", default: [], null: false, array: true
    t.datetime "activated_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "recipient_terms", default: [], null: false, array: true
    t.index ["customer_group_id"], name: "index_commission_rules_on_customer_group_id"
    t.index ["tenant_id"], name: "index_commission_rules_on_tenant_id"
  end

  create_table "copilot_contacts", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "employee_id"
    t.bigint "driver_id"
    t.string "name", null: false
    t.string "phone", null: false
    t.enum "profile_type", null: false, enum_type: "copilot_contact_profile_type"
    t.string "default_plate"
    t.datetime "activated_at", default: -> { "CURRENT_TIMESTAMP" }
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["driver_id"], name: "index_copilot_contacts_on_driver_id"
    t.index ["employee_id"], name: "index_copilot_contacts_on_employee_id"
    t.index ["tenant_id", "phone"], name: "index_copilot_contacts_on_tenant_id_and_phone", unique: true
  end

  create_table "copilot_conversations", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "contact_id", null: false
    t.datetime "started_at", null: false
    t.datetime "last_activity_at", null: false
    t.text "summary"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "summarized_at"
    t.datetime "attendant_requested_at"
    t.index ["contact_id", "last_activity_at"], name: "index_copilot_conversations_on_contact_id_and_last_activity_at"
    t.index ["tenant_id", "last_activity_at"], name: "index_copilot_conversations_on_tenant_id_and_last_activity_at"
  end

  create_table "copilot_faqs", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.text "question", null: false
    t.text "answer", null: false
    t.string "category"
    t.datetime "activated_at", default: -> { "CURRENT_TIMESTAMP" }
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["tenant_id"], name: "index_copilot_faqs_on_tenant_id"
  end

  create_table "copilot_messages", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "conversation_id", null: false
    t.bigint "whatsapp_message_id", null: false
    t.integer "input_tokens"
    t.integer "output_tokens"
    t.jsonb "tools_used", default: [], null: false
    t.text "error_message"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "transcription"
    t.string "reply_delivery_id"
    t.index ["conversation_id"], name: "index_copilot_messages_on_conversation_id"
    t.index ["tenant_id"], name: "index_copilot_messages_on_tenant_id"
    t.index ["whatsapp_message_id"], name: "index_copilot_messages_on_whatsapp_message_id", unique: true
  end

  create_table "customer_groups", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.string "name", null: false
    t.string "terms", default: [], null: false, array: true
    t.datetime "activated_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "toll_reimbursed", default: false, null: false
    t.datetime "pays_advance_icms_at"
    t.datetime "in_export_summary_at"
    t.datetime "in_cargo_shipments_at"
    t.datetime "requires_order_number_at"
    t.datetime "classified_by_city_at"
    t.index ["tenant_id", "name"], name: "index_customer_groups_on_tenant_id_and_name", unique: true
    t.index ["tenant_id"], name: "index_customer_groups_on_tenant_id"
  end

  create_table "disciplinary_actions", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "employee_id", null: false
    t.enum "kind_type", null: false, enum_type: "disciplinary_action_kind_type"
    t.date "occurred_on", null: false
    t.text "reason", null: false
    t.text "notes"
    t.integer "suspension_days"
    t.date "suspension_start_on"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["employee_id"], name: "index_disciplinary_actions_on_employee_id"
    t.index ["tenant_id", "occurred_on"], name: "index_disciplinary_actions_on_tenant_id_and_occurred_on"
    t.index ["tenant_id"], name: "index_disciplinary_actions_on_tenant_id"
  end

  create_table "distance_adjustments", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.string "transport_document_number", null: false
    t.decimal "distance_km", precision: 14, scale: 2, null: false
    t.datetime "applied_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["tenant_id", "transport_document_number"], name: "idx_on_tenant_id_transport_document_number_430c6a051e", unique: true
    t.index ["tenant_id"], name: "index_distance_adjustments_on_tenant_id"
  end

  create_table "drivers", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "code", null: false
    t.string "display_name"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["tenant_id", "code"], name: "index_drivers_on_tenant_id_and_code", unique: true
  end

  create_table "emergency_contacts", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "employee_id", null: false
    t.string "name", null: false
    t.enum "relationship_type", enum_type: "emergency_contact_relationship_type"
    t.string "phone"
    t.string "secondary_phone"
    t.text "notes"
    t.integer "position", default: 1, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["employee_id"], name: "index_emergency_contacts_on_employee_id"
    t.index ["tenant_id"], name: "index_emergency_contacts_on_tenant_id"
  end

  create_table "employees", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "driver_id"
    t.bigint "workshop_employee_id"
    t.string "name", null: false
    t.string "nickname"
    t.string "legal_id"
    t.enum "company_type", null: false, enum_type: "employee_company_type"
    t.string "registration"
    t.string "role"
    t.string "cost_center"
    t.enum "gender_type", null: false, enum_type: "employee_gender_type"
    t.date "born_on"
    t.date "admitted_on"
    t.enum "work_schedule_type", default: "five_two", null: false, enum_type: "employee_work_schedule_type"
    t.datetime "activated_at", default: -> { "CURRENT_TIMESTAMP" }
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "job_position_id"
    t.integer "first_experience_days", default: 45, null: false
    t.date "dismissed_on"
    t.date "severance_paid_on"
    t.enum "fixed_day_off_type", enum_type: "weekday_type"
    t.datetime "in_cargo_shipments_at"
    t.index ["driver_id"], name: "index_employees_on_driver_id", unique: true
    t.index ["job_position_id"], name: "index_employees_on_job_position_id"
    t.index ["tenant_id", "legal_id"], name: "index_employees_on_tenant_id_and_legal_id", unique: true
    t.index ["tenant_id"], name: "index_employees_on_tenant_id"
    t.index ["workshop_employee_id"], name: "index_employees_on_workshop_employee_id", unique: true
  end

  create_table "empty_leg_reviews", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "user_id"
    t.bigint "next_manifest_code", null: false
    t.bigint "previous_manifest_code"
    t.enum "decision_type", null: false, enum_type: "empty_leg_review_decision_type"
    t.text "reason", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["tenant_id", "next_manifest_code"], name: "index_empty_leg_reviews_on_tenant_id_and_next_manifest_code"
    t.index ["user_id"], name: "index_empty_leg_reviews_on_user_id"
  end

  create_table "empty_leg_transport_documents", force: :cascade do |t|
    t.bigint "empty_leg_id", null: false
    t.bigint "tenant_id", null: false
    t.bigint "transport_document_code", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["empty_leg_id", "transport_document_code"], name: "idx_on_empty_leg_id_transport_document_code_3c223e12fa", unique: true
    t.index ["tenant_id", "transport_document_code"], name: "idx_on_tenant_id_transport_document_code_eeccd5d4d4"
  end

  create_table "empty_legs", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.string "plate", null: false
    t.bigint "previous_manifest_code"
    t.bigint "next_manifest_code"
    t.bigint "origin_id"
    t.bigint "destination_id"
    t.bigint "road_route_id"
    t.decimal "distance_km", precision: 14, scale: 2
    t.enum "precision_type", enum_type: "location_precision_type"
    t.enum "status_type", null: false, enum_type: "empty_leg_status_type"
    t.datetime "calculated_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "previous_transport_document_code"
    t.bigint "next_transport_document_code"
    t.index ["destination_id"], name: "index_empty_legs_on_destination_id"
    t.index ["origin_id"], name: "index_empty_legs_on_origin_id"
    t.index ["road_route_id"], name: "index_empty_legs_on_road_route_id"
    t.index ["tenant_id", "next_manifest_code"], name: "index_empty_legs_on_tenant_id_and_next_manifest_code", unique: true
    t.index ["tenant_id", "next_transport_document_code"], name: "index_empty_legs_on_tenant_id_and_next_transport_document_code", unique: true
    t.index ["tenant_id", "plate"], name: "index_empty_legs_on_tenant_id_and_plate"
    t.index ["tenant_id", "previous_manifest_code"], name: "index_empty_legs_on_tenant_id_and_previous_manifest_code"
    t.index ["tenant_id", "previous_transport_document_code"], name: "idx_on_tenant_id_previous_transport_document_code_d369482e16"
  end

  create_table "evolution_accounts", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.string "url"
    t.text "api_key"
    t.string "instance_name"
    t.text "instance_token"
    t.text "webhook_token"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.enum "connection_status_type", enum_type: "evolution_account_connection_status_type"
    t.datetime "connection_changed_at"
    t.datetime "connection_lost_at"
    t.datetime "connection_reported_at"
    t.datetime "health_failed_at"
    t.datetime "health_notified_at"
    t.index ["tenant_id"], name: "index_evolution_accounts_on_tenant_id", unique: true
  end

  create_table "evolution_instances", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.string "name", null: false
    t.string "instance_name", null: false
    t.enum "mode_type", default: "team", null: false, enum_type: "evolution_instance_mode_type"
    t.datetime "default_at"
    t.datetime "activated_at", default: -> { "CURRENT_TIMESTAMP" }
    t.text "instance_token"
    t.text "webhook_token"
    t.enum "connection_status_type", enum_type: "evolution_account_connection_status_type"
    t.datetime "connection_changed_at"
    t.datetime "connection_lost_at"
    t.datetime "connection_reported_at"
    t.datetime "health_failed_at"
    t.datetime "health_notified_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["tenant_id", "instance_name"], name: "index_evolution_instances_on_tenant_id_and_instance_name", unique: true
    t.index ["tenant_id"], name: "index_evolution_instances_on_default_of_tenant", unique: true, where: "(default_at IS NOT NULL)"
  end

  create_table "excluded_drivers", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "code", null: false
    t.string "name"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["tenant_id", "code"], name: "index_excluded_drivers_on_tenant_id_and_code", unique: true
    t.index ["tenant_id"], name: "index_excluded_drivers_on_tenant_id"
  end

  create_table "excluded_issuers", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.integer "code", null: false
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "activated_at", default: -> { "CURRENT_TIMESTAMP" }
    t.index ["tenant_id", "code"], name: "index_excluded_issuers_on_tenant_id_and_code", unique: true
    t.index ["tenant_id"], name: "index_excluded_issuers_on_tenant_id"
  end

  create_table "export_plants", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "customer_group_id", null: false
    t.string "name", null: false
    t.string "cities", default: [], null: false, array: true
    t.datetime "activated_at", default: -> { "CURRENT_TIMESTAMP" }
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["customer_group_id"], name: "index_export_plants_on_customer_group_id"
    t.index ["tenant_id", "customer_group_id", "name"], name: "idx_on_tenant_id_customer_group_id_name_f57016730f", unique: true
    t.index ["tenant_id"], name: "index_export_plants_on_tenant_id"
  end

  create_table "export_shipments", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.enum "sender_type", null: false, enum_type: "export_shipment_sender_type"
    t.enum "recipient_type", null: false, enum_type: "export_shipment_recipient_type"
    t.enum "product_type", null: false, enum_type: "export_shipment_product_type"
    t.date "arrived_on", null: false
    t.date "departed_on"
    t.decimal "weight_tons", precision: 10, scale: 3, null: false
    t.string "plate"
    t.string "trailer_plate"
    t.bigint "employee_id"
    t.bigint "argentine_toll_cents"
    t.bigint "customs_cost_cents"
    t.bigint "freight_cents"
    t.datetime "canceled_at"
    t.bigint "created_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "national_invoice_numbers", default: [], null: false, array: true
    t.index ["created_by_id"], name: "index_export_shipments_on_created_by_id"
    t.index ["employee_id"], name: "index_export_shipments_on_employee_id"
    t.index ["tenant_id", "arrived_on"], name: "index_export_shipments_on_tenant_id_and_arrived_on"
    t.index ["tenant_id"], name: "index_export_shipments_on_tenant_id"
  end

  create_table "export_shortcuts", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "customer_group_id"
    t.string "name", null: false
    t.bigint "export_plant_ids", default: [], null: false, array: true
    t.string "countries", default: [], null: false, array: true
    t.integer "position", default: 0, null: false
    t.datetime "activated_at", default: -> { "CURRENT_TIMESTAMP" }
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["customer_group_id"], name: "index_export_shortcuts_on_customer_group_id"
    t.index ["tenant_id", "name"], name: "index_export_shortcuts_on_tenant_id_and_name", unique: true
    t.index ["tenant_id"], name: "index_export_shortcuts_on_tenant_id"
  end

  create_table "flipper_features", force: :cascade do |t|
    t.string "key", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_flipper_features_on_key", unique: true
  end

  create_table "flipper_gates", force: :cascade do |t|
    t.string "feature_key", null: false
    t.string "key", null: false
    t.text "value"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["feature_key", "key", "value"], name: "index_flipper_gates_on_feature_key_and_key_and_value", unique: true
  end

  create_table "freight_expenses", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "transport_document_id", null: false
    t.bigint "commission_rule_id"
    t.enum "kind_type", null: false, enum_type: "freight_expense_kind_type"
    t.bigint "base_cents"
    t.bigint "icms_cents", default: 0, null: false
    t.decimal "percentage", precision: 7, scale: 4
    t.bigint "amount_cents", null: false
    t.datetime "calculated_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "tonnage_rate_id"
    t.decimal "weight_tons", precision: 14, scale: 3
    t.bigint "rate_cents"
    t.bigint "insurance_rate_id"
    t.decimal "iof_percentage", precision: 7, scale: 4
    t.bigint "iof_cents", default: 0, null: false
    t.bigint "truck_group_id"
    t.decimal "international_percentage", precision: 7, scale: 4
    t.bigint "international_insurance_cents", default: 0, null: false
    t.decimal "national_iof_percentage", precision: 7, scale: 4
    t.bigint "national_iof_cents", default: 0, null: false
    t.bigint "anticipation_rate_id"
    t.decimal "anticipation_percentage", precision: 8, scale: 5
    t.index ["anticipation_rate_id"], name: "index_freight_expenses_on_anticipation_rate_id"
    t.index ["commission_rule_id"], name: "index_freight_expenses_on_commission_rule_id"
    t.index ["insurance_rate_id"], name: "index_freight_expenses_on_insurance_rate_id"
    t.index ["tenant_id"], name: "index_freight_expenses_on_tenant_id"
    t.index ["tonnage_rate_id"], name: "index_freight_expenses_on_tonnage_rate_id"
    t.index ["transport_document_id", "kind_type"], name: "index_freight_expenses_on_transport_document_id_and_kind_type", unique: true
    t.index ["truck_group_id"], name: "index_freight_expenses_on_truck_group_id"
  end

  create_table "freight_split_rules", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "customer_group_id", null: false
    t.string "name", null: false
    t.string "origin_city", null: false
    t.string "origin_state", null: false
    t.string "recipient_terms", default: [], null: false, array: true
    t.bigint "rate_cents", null: false
    t.date "valid_month", null: false
    t.string "international_plate", null: false
    t.bigint "international_driver_code"
    t.string "international_driver_name", null: false
    t.datetime "activated_at", default: -> { "CURRENT_TIMESTAMP" }
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.enum "rate_target_type", default: "international", null: false, enum_type: "freight_split_rule_rate_target_type"
    t.index ["customer_group_id"], name: "index_freight_split_rules_on_customer_group_id"
    t.index ["tenant_id"], name: "index_freight_split_rules_on_tenant_id"
  end

  create_table "freight_splits", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "transport_document_id", null: false
    t.bigint "freight_split_rule_id", null: false
    t.decimal "weight_tons", precision: 14, scale: 3, null: false
    t.bigint "rate_cents", null: false
    t.bigint "fleet_amount_cents", null: false
    t.bigint "international_amount_cents", null: false
    t.string "international_plate", null: false
    t.bigint "international_driver_code"
    t.string "international_driver_name", null: false
    t.datetime "calculated_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["freight_split_rule_id"], name: "index_freight_splits_on_freight_split_rule_id"
    t.index ["tenant_id", "international_plate"], name: "index_freight_splits_on_tenant_id_and_international_plate"
    t.index ["tenant_id"], name: "index_freight_splits_on_tenant_id"
    t.index ["transport_document_id"], name: "index_freight_splits_on_transport_document_id", unique: true
  end

  create_table "gallery_folders", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "parent_id"
    t.string "owner_type"
    t.bigint "owner_id"
    t.string "name", null: false
    t.string "path", null: false
    t.string "key"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["owner_type", "owner_id"], name: "index_gallery_folders_on_owner", unique: true
    t.index ["parent_id"], name: "index_gallery_folders_on_parent_id"
    t.index ["tenant_id", "key"], name: "index_gallery_folders_on_tenant_id_and_key", unique: true
    t.index ["tenant_id", "parent_id", "name"], name: "index_gallery_folders_on_tenant_id_and_parent_id_and_name", unique: true, nulls_not_distinct: true
    t.index ["tenant_id"], name: "index_gallery_folders_on_tenant_id"
  end

  create_table "gallery_items", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "folder_id", null: false
    t.bigint "uploaded_by_id"
    t.string "key", null: false
    t.string "filename", null: false
    t.string "content_type", null: false
    t.bigint "byte_size", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["folder_id"], name: "index_gallery_items_on_folder_id"
    t.index ["key"], name: "index_gallery_items_on_key", unique: true
    t.index ["tenant_id"], name: "index_gallery_items_on_tenant_id"
    t.index ["uploaded_by_id"], name: "index_gallery_items_on_uploaded_by_id"
  end

  create_table "good_job_batches", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "description"
    t.jsonb "serialized_properties"
    t.text "on_finish"
    t.text "on_success"
    t.text "on_discard"
    t.text "callback_queue_name"
    t.integer "callback_priority"
    t.datetime "enqueued_at"
    t.datetime "discarded_at"
    t.datetime "finished_at"
    t.datetime "jobs_finished_at"
    t.index ["created_at", "id"], name: "index_good_job_batches_on_created_at_and_id", order: :desc
    t.index ["finished_at"], name: "index_good_job_batches_on_finished_at", where: "(finished_at IS NOT NULL)"
  end

  create_table "good_job_concurrency_claims", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "job_id", null: false
    t.uuid "locked_by_id"
    t.integer "state", limit: 2, null: false
    t.text "key", null: false
    t.index ["job_id"], name: "index_good_job_concurrency_claims_on_job_id"
    t.index ["key", "job_id"], name: "index_good_job_concurrency_claims_on_key_and_job_id", unique: true
    t.index ["key", "state", "created_at"], name: "index_good_job_concurrency_claims_for_promotion"
    t.index ["locked_by_id"], name: "index_good_job_concurrency_claims_on_locked_by_id", where: "(locked_by_id IS NOT NULL)"
  end

  create_table "good_job_executions", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "active_job_id", null: false
    t.text "job_class"
    t.text "queue_name"
    t.jsonb "serialized_params"
    t.datetime "scheduled_at"
    t.datetime "finished_at"
    t.text "error"
    t.integer "error_event", limit: 2
    t.text "error_backtrace", array: true
    t.uuid "process_id"
    t.interval "duration"
    t.index ["active_job_id", "created_at"], name: "index_good_job_executions_on_active_job_id_and_created_at"
    t.index ["process_id", "created_at"], name: "index_good_job_executions_on_process_id_and_created_at"
    t.index ["scheduled_at"], name: "index_good_job_executions_on_scheduled_at"
  end

  create_table "good_job_processes", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.jsonb "state"
    t.integer "lock_type", limit: 2
  end

  create_table "good_job_settings", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.text "key"
    t.jsonb "value"
    t.index ["key"], name: "index_good_job_settings_on_key", unique: true
  end

  create_table "good_jobs", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.text "queue_name"
    t.integer "priority"
    t.jsonb "serialized_params"
    t.datetime "scheduled_at"
    t.datetime "performed_at"
    t.datetime "finished_at"
    t.text "error"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.uuid "active_job_id"
    t.text "concurrency_key"
    t.text "cron_key"
    t.uuid "retried_good_job_id"
    t.datetime "cron_at"
    t.uuid "batch_id"
    t.uuid "batch_callback_id"
    t.boolean "is_discrete"
    t.integer "executions_count"
    t.text "job_class"
    t.integer "error_event", limit: 2
    t.text "labels", array: true
    t.uuid "locked_by_id"
    t.datetime "locked_at"
    t.integer "lock_type", limit: 2
    t.index ["active_job_id", "created_at"], name: "index_good_jobs_on_active_job_id_and_created_at"
    t.index ["batch_callback_id"], name: "index_good_jobs_on_batch_callback_id", where: "(batch_callback_id IS NOT NULL)"
    t.index ["batch_callback_id"], name: "index_good_jobs_on_batch_callback_id_unfinished", where: "((batch_callback_id IS NOT NULL) AND (finished_at IS NULL))"
    t.index ["batch_id"], name: "index_good_jobs_on_batch_id", where: "(batch_id IS NOT NULL)"
    t.index ["batch_id"], name: "index_good_jobs_on_batch_id_unfinished", where: "((batch_id IS NOT NULL) AND (finished_at IS NULL))"
    t.index ["concurrency_key", "created_at"], name: "index_good_jobs_on_concurrency_key_and_created_at"
    t.index ["concurrency_key"], name: "index_good_jobs_on_concurrency_key_when_unfinished", where: "(finished_at IS NULL)"
    t.index ["created_at"], name: "index_good_jobs_on_created_at"
    t.index ["cron_key", "created_at"], name: "index_good_jobs_on_cron_key_and_created_at_cond", where: "(cron_key IS NOT NULL)"
    t.index ["cron_key", "cron_at"], name: "index_good_jobs_on_cron_key_and_cron_at_cond", unique: true, order: { cron_at: "DESC NULLS LAST" }, where: "(cron_key IS NOT NULL)"
    t.index ["finished_at"], name: "index_good_jobs_jobs_on_finished_at_only", where: "(finished_at IS NOT NULL)"
    t.index ["finished_at"], name: "index_good_jobs_on_discarded", order: :desc, where: "((finished_at IS NOT NULL) AND (error IS NOT NULL))"
    t.index ["id"], name: "index_good_jobs_on_unfinished_or_errored", where: "((finished_at IS NULL) OR (error IS NOT NULL))"
    t.index ["job_class", "finished_at"], name: "index_good_jobs_on_discarded_job_class", where: "((finished_at IS NOT NULL) AND (error IS NOT NULL))"
    t.index ["job_class"], name: "index_good_jobs_on_job_class"
    t.index ["labels"], name: "index_good_jobs_on_labels", where: "(labels IS NOT NULL)", using: :gin
    t.index ["locked_by_id"], name: "index_good_jobs_on_locked_by_id", where: "(locked_by_id IS NOT NULL)"
    t.index ["priority", "created_at"], name: "index_good_job_jobs_for_candidate_lookup", where: "(finished_at IS NULL)"
    t.index ["priority", "scheduled_at", "id"], name: "index_good_jobs_for_candidate_dequeue_unlocked", where: "((finished_at IS NULL) AND (locked_by_id IS NULL))"
    t.index ["priority", "scheduled_at", "id"], name: "index_good_jobs_on_priority_scheduled_at_unfinished", where: "(finished_at IS NULL)"
    t.index ["queue_name", "priority", "created_at"], name: "index_good_jobs_dequeue_by_queue", where: "((finished_at IS NULL) AND (locked_by_id IS NULL))"
    t.index ["queue_name", "priority", "scheduled_at"], name: "index_good_jobs_dequeue_by_queue_scheduled_at", where: "((finished_at IS NULL) AND (locked_by_id IS NULL))"
    t.index ["queue_name", "scheduled_at", "id"], name: "index_good_jobs_on_queue_name_priority_scheduled_at_unfinished", where: "(finished_at IS NULL)"
    t.index ["queue_name"], name: "index_good_jobs_on_queue_name"
    t.index ["scheduled_at", "queue_name"], name: "index_good_jobs_on_scheduled_at_and_queue_name"
    t.index ["scheduled_at"], name: "index_good_jobs_on_scheduled_at", where: "(finished_at IS NULL)"
  end

  create_table "holidays", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.date "date", null: false
    t.string "name", null: false
    t.enum "scope_type", default: "national", null: false, enum_type: "holiday_scope_type"
    t.enum "kind_type", default: "holiday", null: false, enum_type: "holiday_kind_type"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "activated_at", default: -> { "CURRENT_TIMESTAMP" }
    t.index ["tenant_id", "date"], name: "index_holidays_on_tenant_id_and_date", unique: true
    t.index ["tenant_id"], name: "index_holidays_on_tenant_id"
  end

  create_table "insurance_rates", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.decimal "insurance_percentage", precision: 7, scale: 4, null: false
    t.decimal "iof_percentage", precision: 7, scale: 4, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.decimal "international_insurance_percentage", precision: 7, scale: 4, null: false
    t.date "valid_from", default: -> { "CURRENT_DATE" }, null: false
    t.decimal "national_iof_percentage", precision: 7, scale: 4, default: "0.0", null: false
    t.index ["tenant_id", "valid_from"], name: "index_insurance_rates_on_tenant_id_and_valid_from", unique: true
  end

  create_table "job_positions", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.string "name", null: false
    t.datetime "activated_at", default: -> { "CURRENT_TIMESTAMP" }
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.enum "area_type", default: "administrative", null: false, enum_type: "job_position_area_type"
    t.enum "fixed_day_off_type", enum_type: "weekday_type"
    t.index ["tenant_id", "area_type"], name: "index_job_positions_on_tenant_id_and_area_type"
    t.index ["tenant_id", "name"], name: "index_job_positions_on_tenant_id_and_name", unique: true
    t.index ["tenant_id"], name: "index_job_positions_on_tenant_id"
  end

  create_table "life_insurance_policies", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.enum "company_type", null: false, enum_type: "employee_company_type"
    t.bigint "capital_cents", null: false
    t.decimal "premium_rate_per_mille", precision: 8, scale: 4, null: false
    t.decimal "spouse_percentage", precision: 5, scale: 2, default: "50.0", null: false
    t.decimal "children_percentage", precision: 5, scale: 2, default: "10.0", null: false
    t.bigint "funeral_assistance_cents", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["tenant_id", "company_type"], name: "index_life_insurance_policies_on_tenant_id_and_company_type", unique: true
  end

  create_table "life_insurances", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "employee_id", null: false
    t.bigint "life_insurance_policy_id", null: false
    t.bigint "capital_cents"
    t.date "included_on"
    t.date "excluded_on"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.date "capital_changed_on"
    t.index ["employee_id", "included_on"], name: "index_life_insurances_on_employee_id_and_included_on"
    t.index ["employee_id"], name: "index_life_insurances_on_employee_id_not_excluded", unique: true, where: "(excluded_on IS NULL)"
    t.index ["life_insurance_policy_id"], name: "index_life_insurances_on_life_insurance_policy_id"
    t.index ["tenant_id"], name: "index_life_insurances_on_tenant_id"
  end

  create_table "locations", force: :cascade do |t|
    t.string "lookup_key", null: false
    t.string "street"
    t.string "city", null: false
    t.string "state", null: false
    t.decimal "latitude", precision: 10, scale: 7, null: false
    t.decimal "longitude", precision: 10, scale: 7, null: false
    t.enum "precision_type", null: false, enum_type: "location_precision_type"
    t.string "formatted_address"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["latitude", "longitude"], name: "index_locations_on_latitude_and_longitude"
    t.index ["lookup_key"], name: "index_locations_on_lookup_key", unique: true
  end

  create_table "macro_regions", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.string "name", null: false
    t.string "state", null: false
    t.boolean "remaining_state", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "activated_at", default: -> { "CURRENT_TIMESTAMP" }
    t.index ["tenant_id", "name"], name: "index_macro_regions_on_tenant_id_and_name", unique: true
    t.index ["tenant_id", "state"], name: "index_macro_regions_on_remaining_state", unique: true, where: "remaining_state"
    t.index ["tenant_id"], name: "index_macro_regions_on_tenant_id"
  end

  create_table "maintenance_order_items", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "maintenance_order_id", null: false
    t.string "itemizable_type", null: false
    t.bigint "itemizable_id", null: false
    t.string "description", null: false
    t.text "notes"
    t.bigint "total_cents", default: 0, null: false
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["itemizable_type", "itemizable_id"], name: "index_maintenance_order_items_on_itemizable", unique: true
    t.index ["maintenance_order_id", "position"], name: "index_maintenance_order_items_on_order_and_position"
    t.index ["tenant_id"], name: "index_maintenance_order_items_on_tenant_id"
  end

  create_table "maintenance_order_labors", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "maintenance_order_id", null: false
    t.bigint "workshop_employee_id", null: false
    t.date "worked_on", null: false
    t.time "start_time"
    t.time "end_time"
    t.decimal "hours", precision: 6, scale: 2
    t.text "activity"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["maintenance_order_id"], name: "index_maintenance_order_labors_on_maintenance_order_id"
    t.index ["tenant_id"], name: "index_maintenance_order_labors_on_tenant_id"
    t.index ["workshop_employee_id"], name: "index_maintenance_order_labors_on_workshop_employee_id"
  end

  create_table "maintenance_order_mechanics", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "maintenance_order_id", null: false
    t.bigint "workshop_employee_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["maintenance_order_id", "workshop_employee_id"], name: "index_maintenance_order_mechanics_uniqueness", unique: true
    t.index ["maintenance_order_id"], name: "index_maintenance_order_mechanics_on_maintenance_order_id"
    t.index ["tenant_id"], name: "index_maintenance_order_mechanics_on_tenant_id"
    t.index ["workshop_employee_id"], name: "index_maintenance_order_mechanics_on_workshop_employee_id"
  end

  create_table "maintenance_order_parts", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "maintenance_order_id", null: false
    t.string "code"
    t.string "description", null: false
    t.decimal "quantity", precision: 12, scale: 3, null: false
    t.string "unit"
    t.enum "source_type", default: "stock", null: false, enum_type: "maintenance_order_part_source_type"
    t.string "document_number"
    t.bigint "unit_price_cents", default: 0, null: false
    t.bigint "total_cents", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "maintenance_part_id"
    t.text "notes"
    t.index ["maintenance_order_id"], name: "index_maintenance_order_parts_on_maintenance_order_id"
    t.index ["maintenance_part_id"], name: "index_maintenance_order_parts_on_maintenance_part_id"
    t.index ["tenant_id"], name: "index_maintenance_order_parts_on_tenant_id"
  end

  create_table "maintenance_order_services", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "maintenance_order_id", null: false
    t.bigint "supplier_id"
    t.string "description", null: false
    t.string "quote_number"
    t.bigint "quoted_cents"
    t.bigint "approved_cents"
    t.string "approved_by_name"
    t.string "invoice_number"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "maintenance_service_id"
    t.text "notes"
    t.index ["maintenance_order_id"], name: "index_maintenance_order_services_on_maintenance_order_id"
    t.index ["maintenance_service_id"], name: "index_maintenance_order_services_on_maintenance_service_id"
    t.index ["supplier_id"], name: "index_maintenance_order_services_on_supplier_id"
    t.index ["tenant_id"], name: "index_maintenance_order_services_on_tenant_id"
  end

  create_table "maintenance_order_signatures", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "maintenance_order_id", null: false
    t.bigint "workshop_employee_id", null: false
    t.bigint "signed_by_id"
    t.enum "signer_role_type", null: false, enum_type: "maintenance_order_signature_signer_role_type"
    t.string "signer_name", null: false
    t.jsonb "strokes", default: [], null: false
    t.datetime "signed_at", null: false
    t.string "content_digest", null: false
    t.string "ip_address"
    t.string "user_agent"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["maintenance_order_id", "signer_role_type", "workshop_employee_id"], name: "index_maintenance_order_signatures_uniqueness", unique: true
    t.index ["maintenance_order_id"], name: "index_maintenance_order_signatures_on_maintenance_order_id"
    t.index ["signed_by_id"], name: "index_maintenance_order_signatures_on_signed_by_id"
    t.index ["tenant_id"], name: "index_maintenance_order_signatures_on_tenant_id"
    t.index ["workshop_employee_id"], name: "index_maintenance_order_signatures_on_workshop_employee_id"
  end

  create_table "maintenance_orders", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "number", null: false
    t.string "plate", null: false
    t.datetime "opened_at", null: false
    t.integer "odometer_km"
    t.decimal "hour_meter", precision: 10, scale: 1
    t.bigint "driver_code"
    t.string "driver_name"
    t.bigint "supervisor_id"
    t.bigint "opened_by_id"
    t.enum "equipment_type", null: false, enum_type: "maintenance_order_equipment_type"
    t.string "equipment_other"
    t.enum "maintenance_type", null: false, enum_type: "maintenance_order_maintenance_type"
    t.enum "priority_type", default: "medium", null: false, enum_type: "maintenance_order_priority_type"
    t.boolean "vehicle_stopped", default: false, null: false
    t.enum "execution_place_type", default: "internal_workshop", null: false, enum_type: "maintenance_order_execution_place_type"
    t.enum "affected_system_type", null: false, enum_type: "maintenance_order_affected_system_type"
    t.text "reported_defect", null: false
    t.text "diagnosis"
    t.text "performed_service"
    t.enum "release_test_type", enum_type: "maintenance_order_release_test_type"
    t.enum "status_type", default: "open", null: false, enum_type: "maintenance_order_status_type"
    t.datetime "finished_at"
    t.integer "next_preventive_km"
    t.bigint "parts_total_cents", default: 0, null: false
    t.bigint "services_total_cents", default: 0, null: false
    t.bigint "total_cents", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "atua_order_number"
    t.date "posted_on"
    t.bigint "posted_by_id"
    t.boolean "posting_verified", default: false, null: false
    t.bigint "responsible_employee_id"
    t.datetime "estimated_completion_at"
    t.index ["opened_by_id"], name: "index_maintenance_orders_on_opened_by_id"
    t.index ["posted_by_id"], name: "index_maintenance_orders_on_posted_by_id"
    t.index ["responsible_employee_id"], name: "index_maintenance_orders_on_responsible_employee_id"
    t.index ["supervisor_id"], name: "index_maintenance_orders_on_supervisor_id"
    t.index ["tenant_id", "atua_order_number"], name: "index_maintenance_orders_on_tenant_id_and_atua_order_number", unique: true, where: "(atua_order_number IS NOT NULL)"
    t.index ["tenant_id", "number"], name: "index_maintenance_orders_on_tenant_id_and_number", unique: true
    t.index ["tenant_id", "plate"], name: "index_maintenance_orders_on_tenant_id_and_plate"
    t.index ["tenant_id", "status_type"], name: "index_maintenance_orders_on_tenant_id_and_status_type"
    t.index ["tenant_id"], name: "index_maintenance_orders_on_tenant_id"
  end

  create_table "maintenance_part_movements", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "maintenance_part_id", null: false
    t.enum "movement_type", null: false, enum_type: "maintenance_part_movement_type"
    t.date "moved_on", null: false
    t.decimal "quantity", precision: 12, scale: 3, null: false
    t.decimal "balance", precision: 12, scale: 3, null: false
    t.bigint "unit_cost_cents"
    t.bigint "supplier_id"
    t.string "invoice_number"
    t.bigint "maintenance_order_id"
    t.bigint "maintenance_order_part_id"
    t.bigint "created_by_id"
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_by_id"], name: "index_maintenance_part_movements_on_created_by_id"
    t.index ["maintenance_order_id"], name: "index_maintenance_part_movements_on_maintenance_order_id"
    t.index ["maintenance_order_part_id"], name: "index_maintenance_part_movements_on_maintenance_order_part_id", unique: true
    t.index ["maintenance_part_id", "moved_on"], name: "idx_on_maintenance_part_id_moved_on_794c290293"
    t.index ["maintenance_part_id"], name: "index_maintenance_part_movements_on_maintenance_part_id"
    t.index ["supplier_id"], name: "index_maintenance_part_movements_on_supplier_id"
    t.index ["tenant_id"], name: "index_maintenance_part_movements_on_tenant_id"
  end

  create_table "maintenance_parts", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.string "code"
    t.string "description", null: false
    t.string "unit"
    t.string "brand"
    t.bigint "unit_price_cents", default: 0, null: false
    t.decimal "quantity", precision: 12, scale: 3, default: "0.0", null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["tenant_id", "code"], name: "index_maintenance_parts_on_tenant_id_and_code", unique: true, where: "(code IS NOT NULL)"
    t.index ["tenant_id", "description"], name: "index_maintenance_parts_on_tenant_id_and_description", unique: true
    t.index ["tenant_id"], name: "index_maintenance_parts_on_tenant_id"
  end

  create_table "maintenance_services", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.string "code"
    t.string "description", null: false
    t.bigint "price_cents", default: 0, null: false
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["tenant_id", "code"], name: "index_maintenance_services_on_tenant_id_and_code", unique: true, where: "(code IS NOT NULL)"
    t.index ["tenant_id", "description"], name: "index_maintenance_services_on_tenant_id_and_description", unique: true
    t.index ["tenant_id"], name: "index_maintenance_services_on_tenant_id"
  end

  create_table "medical_certificates", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "employee_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["employee_id"], name: "index_medical_certificates_on_employee_id"
    t.index ["tenant_id"], name: "index_medical_certificates_on_tenant_id"
  end

  create_table "open_ai_accounts", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.text "api_key"
    t.string "default_model", default: "gpt-6-luna", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "input_token_price_cents"
    t.bigint "output_token_price_cents"
    t.index ["tenant_id"], name: "index_open_ai_accounts_on_tenant_id", unique: true
  end

  create_table "own_fleets", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.string "plates", default: [], null: false, array: true
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "goal_excluded_plates", default: [], null: false, array: true
    t.index ["tenant_id"], name: "index_own_fleets_on_tenant_id", unique: true
  end

  create_table "product_groups", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "parent_id"
    t.string "name", null: false
    t.string "product_names", default: [], null: false, array: true
    t.datetime "activated_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["parent_id"], name: "index_product_groups_on_parent_id"
    t.index ["tenant_id", "parent_id", "name"], name: "index_product_groups_on_tenant_id_and_parent_id_and_name", unique: true, nulls_not_distinct: true
    t.index ["tenant_id"], name: "index_product_groups_on_tenant_id"
  end

  create_table "r2_accounts", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.string "account_id"
    t.string "bucket"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["tenant_id"], name: "index_r2_accounts_on_tenant_id", unique: true
  end

  create_table "resource_groups", force: :cascade do |t|
    t.string "name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_resource_groups_on_name", unique: true
  end

  create_table "resources", force: :cascade do |t|
    t.string "name", null: false
    t.string "slug", null: false
    t.boolean "writable", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "activated_at", default: -> { "CURRENT_TIMESTAMP" }
    t.bigint "resource_group_id"
    t.text "description"
    t.index ["resource_group_id"], name: "index_resources_on_resource_group_id"
    t.index ["slug"], name: "index_resources_on_slug", unique: true
  end

  create_table "revenue_goals", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.date "month", null: false
    t.enum "target_type", null: false, enum_type: "revenue_goal_target_type"
    t.string "plate"
    t.bigint "customer_group_id"
    t.bigint "amount_cents", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "macro_region_id"
    t.bigint "driver_code"
    t.bigint "truck_group_id"
    t.index ["customer_group_id"], name: "index_revenue_goals_on_customer_group_id"
    t.index ["macro_region_id"], name: "index_revenue_goals_on_macro_region_id"
    t.index ["tenant_id", "month", "target_type", "plate", "customer_group_id", "macro_region_id", "truck_group_id"], name: "index_revenue_goals_on_target", unique: true, nulls_not_distinct: true
    t.index ["tenant_id"], name: "index_revenue_goals_on_tenant_id"
    t.index ["truck_group_id"], name: "index_revenue_goals_on_truck_group_id"
  end

  create_table "revenue_projection_daily_totals", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.date "date", null: false
    t.integer "wday", null: false
    t.enum "day_type", default: "regular", null: false, enum_type: "revenue_projection_day_type"
    t.bigint "billed_cents", default: 0, null: false
    t.integer "documents_count", default: 0, null: false
    t.bigint "hourly_cents", default: [], null: false, array: true
    t.datetime "consolidated_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["tenant_id", "date"], name: "index_revenue_projection_daily_totals_on_tenant_id_and_date", unique: true
  end

  create_table "revenue_projection_day_forecasts", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.date "date", null: false
    t.integer "wday", null: false
    t.enum "day_type", default: "regular", null: false, enum_type: "revenue_projection_day_type"
    t.bigint "typical_cents", null: false
    t.decimal "factor", precision: 6, scale: 4, null: false
    t.bigint "forecast_cents", null: false
    t.bigint "low_cents", null: false
    t.bigint "high_cents", null: false
    t.bigint "actual_cents"
    t.decimal "error_ratio", precision: 8, scale: 4
    t.boolean "backfilled", default: false, null: false
    t.datetime "forecast_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["tenant_id", "date"], name: "index_revenue_projection_day_forecasts_on_tenant_id_and_date", unique: true
  end

  create_table "revenue_projection_day_notes", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "user_id", null: false
    t.date "date", null: false
    t.text "body", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["tenant_id", "date"], name: "index_revenue_projection_day_notes_on_tenant_id_and_date", unique: true
    t.index ["user_id"], name: "index_revenue_projection_day_notes_on_user_id"
  end

  create_table "revenue_projection_factors", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.enum "factor_type", null: false, enum_type: "revenue_projection_factor_type"
    t.integer "wday"
    t.decimal "value", precision: 6, scale: 4, null: false
    t.integer "observations_count", default: 0, null: false
    t.boolean "learned", default: false, null: false
    t.datetime "learned_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["tenant_id", "factor_type", "wday"], name: "idx_on_tenant_id_factor_type_wday_d8a11b5f56", unique: true, nulls_not_distinct: true
  end

  create_table "revenue_projection_month_factors", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.date "month", null: false
    t.decimal "value", precision: 6, scale: 4, null: false
    t.integer "observations_count", default: 0, null: false
    t.datetime "learned_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["tenant_id", "month"], name: "index_revenue_projection_month_factors_on_tenant_id_and_month", unique: true
  end

  create_table "revenue_projection_snapshots", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.enum "period_type", null: false, enum_type: "revenue_projection_period_type"
    t.date "period_start", null: false
    t.date "period_end", null: false
    t.date "taken_on", null: false
    t.datetime "reference_at", null: false
    t.bigint "realized_cents", default: 0, null: false
    t.bigint "projected_cents", default: 0, null: false
    t.bigint "low_cents", default: 0, null: false
    t.bigint "high_cents", default: 0, null: false
    t.jsonb "days", default: [], null: false
    t.boolean "reconstructed", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "current_projected_cents"
    t.bigint "current_low_cents"
    t.bigint "current_high_cents"
    t.datetime "current_reference_at"
    t.datetime "current_refreshed_at"
    t.index ["tenant_id", "period_type", "period_start", "taken_on"], name: "idx_on_tenant_id_period_type_period_start_taken_on_fad3550f68", unique: true
  end

  create_table "risk_assessments", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "employee_id", null: false
    t.enum "provider_type", null: false, enum_type: "risk_assessment_provider_type"
    t.enum "status_type", enum_type: "risk_assessment_status_type"
    t.integer "score"
    t.date "valid_until"
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["employee_id", "provider_type"], name: "index_risk_assessments_on_employee_id_and_provider_type", unique: true
    t.index ["tenant_id", "valid_until"], name: "index_risk_assessments_on_tenant_id_and_valid_until"
    t.index ["tenant_id"], name: "index_risk_assessments_on_tenant_id"
  end

  create_table "road_routes", force: :cascade do |t|
    t.bigint "origin_id", null: false
    t.bigint "destination_id", null: false
    t.decimal "distance_km", precision: 14, scale: 2, null: false
    t.integer "travel_time_seconds"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["destination_id"], name: "index_road_routes_on_destination_id"
    t.index ["origin_id", "destination_id"], name: "index_road_routes_on_origin_id_and_destination_id", unique: true
  end

  create_table "route_distances", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "customer_code", null: false
    t.string "origin_city", null: false
    t.string "origin_state", null: false
    t.string "destination_city", null: false
    t.string "destination_state", null: false
    t.decimal "distance_km", precision: 14, scale: 2, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "activated_at", default: -> { "CURRENT_TIMESTAMP" }
    t.index ["tenant_id", "customer_code", "origin_state", "origin_city", "destination_state", "destination_city"], name: "index_route_distances_on_customer_and_route", unique: true
    t.index ["tenant_id"], name: "index_route_distances_on_tenant_id"
  end

  create_table "suppliers", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.string "name", null: false
    t.string "document"
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["tenant_id", "name"], name: "index_suppliers_on_tenant_id_and_name", unique: true
    t.index ["tenant_id"], name: "index_suppliers_on_tenant_id"
  end

  create_table "tenants", force: :cascade do |t|
    t.string "name", null: false
    t.string "legal_id", null: false
    t.string "trade_name", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.string "atua_url"
    t.text "atua_device_token"
    t.text "atua_device_hash"
    t.index ["legal_id"], name: "index_tenants_on_legal_id", unique: true
  end

  create_table "time_card_days", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "time_card_id", null: false
    t.bigint "employee_id", null: false
    t.date "date", null: false
    t.enum "status_type", null: false, enum_type: "time_card_day_status_type"
    t.string "punches", default: [], null: false, array: true
    t.string "manual_punches", default: [], null: false, array: true
    t.integer "normal_minutes", default: 0, null: false
    t.integer "absence_minutes", default: 0, null: false
    t.integer "overtime_50_minutes", default: 0, null: false
    t.integer "overtime_100_minutes", default: 0, null: false
    t.integer "night_minutes", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["employee_id", "date"], name: "index_time_card_days_on_employee_id_and_date", unique: true
    t.index ["tenant_id"], name: "index_time_card_days_on_tenant_id"
    t.index ["time_card_id"], name: "index_time_card_days_on_time_card_id"
  end

  create_table "time_cards", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "employee_id", null: false
    t.date "start_on", null: false
    t.date "end_on", null: false
    t.integer "normal_minutes", default: 0, null: false
    t.integer "absence_minutes", default: 0, null: false
    t.integer "overtime_50_minutes", default: 0, null: false
    t.integer "overtime_100_minutes", default: 0, null: false
    t.integer "night_minutes", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["employee_id", "start_on"], name: "index_time_cards_on_employee_id_and_start_on", unique: true
    t.index ["employee_id"], name: "index_time_cards_on_employee_id"
    t.index ["tenant_id", "start_on"], name: "index_time_cards_on_tenant_id_and_start_on"
    t.index ["tenant_id"], name: "index_time_cards_on_tenant_id"
  end

  create_table "tomtom_accounts", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.text "api_key"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["tenant_id"], name: "index_tomtom_accounts_on_tenant_id", unique: true
  end

  create_table "tonnage_rates", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "customer_group_id", null: false
    t.string "name", null: false
    t.string "nickname"
    t.string "origin_city", null: false
    t.string "origin_state", null: false
    t.date "valid_month", null: false
    t.bigint "rate_cents", null: false
    t.datetime "activated_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "copied_from_id"
    t.index ["copied_from_id"], name: "index_tonnage_rates_on_copied_from_id"
    t.index ["customer_group_id"], name: "index_tonnage_rates_on_customer_group_id"
    t.index ["tenant_id", "valid_month"], name: "index_tonnage_rates_on_tenant_id_and_valid_month"
    t.index ["tenant_id"], name: "index_tonnage_rates_on_tenant_id"
  end

  create_table "truck_group_fuel_rates", force: :cascade do |t|
    t.bigint "truck_group_id", null: false
    t.date "valid_month", null: false
    t.decimal "percentage", precision: 7, scale: 4, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["truck_group_id", "valid_month"], name: "index_truck_group_fuel_rates_on_truck_group_id_and_valid_month", unique: true
  end

  create_table "truck_group_plates", force: :cascade do |t|
    t.bigint "truck_group_id", null: false
    t.string "plate", null: false
    t.date "started_on"
    t.date "ended_on"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["truck_group_id", "plate"], name: "index_truck_group_plates_on_truck_group_id_and_plate"
  end

  create_table "truck_groups", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.string "name", null: false
    t.integer "axles", default: [], null: false, array: true
    t.decimal "fuel_percentage", precision: 7, scale: 4, default: "0.0", null: false
    t.datetime "activated_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.boolean "remaining_axles", default: false, null: false
    t.string "plates", default: [], null: false, array: true
    t.index ["tenant_id", "name"], name: "index_truck_groups_on_tenant_id_and_name", unique: true
    t.index ["tenant_id"], name: "index_truck_groups_on_remaining_axles", unique: true, where: "(remaining_axles AND (activated_at IS NOT NULL))"
    t.index ["tenant_id"], name: "index_truck_groups_on_tenant_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "email", default: "", null: false
    t.string "encrypted_password", default: "", null: false
    t.string "reset_password_token"
    t.datetime "reset_password_sent_at"
    t.datetime "remember_created_at"
    t.integer "sign_in_count", default: 0, null: false
    t.datetime "current_sign_in_at"
    t.datetime "last_sign_in_at"
    t.inet "current_sign_in_ip"
    t.inet "last_sign_in_ip"
    t.string "confirmation_token"
    t.datetime "confirmed_at"
    t.datetime "confirmation_sent_at"
    t.string "unconfirmed_email"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "tenant_id", null: false
    t.string "name", null: false
    t.string "phone"
    t.enum "user_type", default: "operator", null: false, enum_type: "user_type"
    t.datetime "activated_at"
    t.datetime "password_change_required_at"
    t.index ["confirmation_token"], name: "index_users_on_confirmation_token", unique: true
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
    t.index ["tenant_id"], name: "index_users_on_tenant_id"
    t.index ["tenant_id"], name: "index_users_on_tenant_id_where_owner_user_type", unique: true, where: "(user_type = 'owner'::user_type)"
  end

  create_table "vacations", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "employee_id", null: false
    t.date "acquisition_start_on", null: false
    t.date "start_on", null: false
    t.date "end_on", null: false
    t.integer "sold_days", default: 0, null: false
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["employee_id", "start_on"], name: "index_vacations_on_employee_id_and_start_on"
    t.index ["employee_id"], name: "index_vacations_on_employee_id"
    t.index ["tenant_id", "start_on"], name: "index_vacations_on_tenant_id_and_start_on"
    t.index ["tenant_id"], name: "index_vacations_on_tenant_id"
  end

  create_table "vehicle_component_changes", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.string "plate", null: false
    t.enum "component_type", null: false, enum_type: "vehicle_component_change_component_type"
    t.date "changed_on", null: false
    t.integer "odometer_km", null: false
    t.integer "interval_km", null: false
    t.text "notes"
    t.bigint "created_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "atua_expense_id"
    t.datetime "odometer_review_at"
    t.index ["atua_expense_id"], name: "index_vehicle_component_changes_on_atua_expense_id", unique: true
    t.index ["created_by_id"], name: "index_vehicle_component_changes_on_created_by_id"
    t.index ["tenant_id", "plate", "component_type", "changed_on"], name: "idx_on_tenant_id_plate_component_type_changed_on_5d56fe75f1"
    t.index ["tenant_id"], name: "index_vehicle_component_changes_on_tenant_id"
  end

  create_table "vehicle_positions", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.string "plate", null: false
    t.bigint "gerensat_vehicle_code"
    t.datetime "recorded_at"
    t.float "latitude"
    t.float "longitude"
    t.integer "speed"
    t.string "ignition"
    t.string "movement_status"
    t.string "address"
    t.string "reference"
    t.bigint "gerensat_driver_code"
    t.string "driver_name"
    t.bigint "gerensat_trip_code"
    t.datetime "estimated_arrival_at"
    t.string "logistic_status"
    t.bigint "remaining_distance_meters"
    t.datetime "synced_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["tenant_id", "plate"], name: "index_vehicle_positions_on_tenant_id_and_plate", unique: true
  end

  create_table "vehicle_stops", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.string "plate", null: false
    t.datetime "arrived_at", null: false
    t.datetime "last_seen_at", null: false
    t.datetime "left_at"
    t.float "latitude"
    t.float "longitude"
    t.string "address"
    t.enum "source_type", default: "tracker", null: false, enum_type: "vehicle_stop_source_type"
    t.enum "kind_type", enum_type: "vehicle_stop_kind_type"
    t.enum "precision_type", enum_type: "vehicle_stop_precision_type"
    t.string "customer_name"
    t.string "city"
    t.string "state"
    t.bigint "manifest_code"
    t.bigint "adjusted_by_id"
    t.datetime "adjusted_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["adjusted_by_id"], name: "index_vehicle_stops_on_adjusted_by_id"
    t.index ["tenant_id", "arrived_at"], name: "index_vehicle_stops_on_tenant_id_and_arrived_at"
    t.index ["tenant_id", "plate", "arrived_at"], name: "index_vehicle_stops_on_tenant_id_and_plate_and_arrived_at"
    t.index ["tenant_id", "plate"], name: "index_vehicle_stops_on_ongoing_plate", unique: true, where: "(left_at IS NULL)"
  end

  create_table "whatsapp_devices", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "user_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["tenant_id"], name: "index_whatsapp_devices_on_tenant_id"
    t.index ["user_id"], name: "index_whatsapp_devices_on_user_id", unique: true
  end

  create_table "whatsapp_messages", force: :cascade do |t|
    t.string "external_id"
    t.string "sender"
    t.string "phone"
    t.string "sender_name"
    t.string "content_type", null: false
    t.text "body"
    t.datetime "sent_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "device_id"
    t.enum "direction_type", default: "received", null: false, enum_type: "whatsapp_message_direction_type"
    t.bigint "tenant_id", null: false
    t.enum "provider_type", default: "evolution", enum_type: "whatsapp_message_provider_type"
    t.enum "status_type", enum_type: "whatsapp_message_status_type"
    t.text "error_message"
    t.string "delivery_id"
    t.string "first_delivery_id"
    t.bigint "evolution_instance_id"
    t.enum "origin_type", enum_type: "whatsapp_message_origin_type"
    t.index ["delivery_id"], name: "index_whatsapp_messages_on_delivery_id", unique: true, where: "(delivery_id IS NOT NULL)"
    t.index ["device_id"], name: "index_whatsapp_messages_on_device_id"
    t.index ["evolution_instance_id"], name: "index_whatsapp_messages_on_evolution_instance_id"
    t.index ["first_delivery_id"], name: "index_whatsapp_messages_on_first_delivery_id"
    t.index ["phone"], name: "index_whatsapp_messages_on_phone"
    t.index ["sent_at"], name: "index_whatsapp_messages_on_sent_at"
    t.index ["tenant_id", "evolution_instance_id", "sender", "external_id"], name: "index_whatsapp_messages_on_instance_sender_and_external_id", unique: true, where: "((external_id IS NOT NULL) AND (provider_type = 'evolution'::whatsapp_message_provider_type))", nulls_not_distinct: true
    t.index ["tenant_id"], name: "index_whatsapp_messages_on_tenant_id"
  end

  create_table "work_schedule_days", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.bigint "employee_id", null: false
    t.bigint "city_id"
    t.date "date", null: false
    t.enum "kind_type", null: false, enum_type: "work_schedule_day_kind_type"
    t.enum "leave_reason_type", enum_type: "work_schedule_day_leave_reason_type"
    t.text "notes"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.datetime "fixed_at"
    t.bigint "medical_certificate_id"
    t.index ["city_id"], name: "index_work_schedule_days_on_city_id"
    t.index ["employee_id", "date"], name: "index_work_schedule_days_on_employee_id_and_date", unique: true
    t.index ["medical_certificate_id"], name: "index_work_schedule_days_on_medical_certificate_id"
    t.index ["tenant_id", "date"], name: "index_work_schedule_days_on_tenant_id_and_date"
    t.index ["tenant_id"], name: "index_work_schedule_days_on_tenant_id"
  end

  create_table "workshop_employees", force: :cascade do |t|
    t.bigint "tenant_id", null: false
    t.string "name", null: false
    t.enum "role_type", default: "mechanic", null: false, enum_type: "workshop_employee_role_type"
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["tenant_id", "name"], name: "index_workshop_employees_on_tenant_id_and_name", unique: true
    t.index ["tenant_id"], name: "index_workshop_employees_on_tenant_id"
  end

  add_foreign_key "accesses", "resources"
  add_foreign_key "accesses", "tenants"
  add_foreign_key "accesses", "users"
  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "admin_http_requests", "atua_imports", on_delete: :nullify
  add_foreign_key "admin_http_requests", "tenants", on_delete: :nullify
  add_foreign_key "admin_sessions", "admin_users", column: "user_id"
  add_foreign_key "anticipation_rates", "customer_groups"
  add_foreign_key "anticipation_rates", "tenants"
  add_foreign_key "atua_accounts", "tenants"
  add_foreign_key "atua_customers", "atua_imports", on_delete: :nullify
  add_foreign_key "atua_customers", "customer_groups"
  add_foreign_key "atua_customers", "tenants"
  add_foreign_key "atua_device_registrations", "tenants"
  add_foreign_key "atua_expense_allocations", "atua_expenses", column: "expense_id", on_delete: :cascade
  add_foreign_key "atua_expense_allocations", "atua_transport_documents", column: "transport_document_id", on_delete: :cascade
  add_foreign_key "atua_expense_allocations", "tenants"
  add_foreign_key "atua_expenses", "atua_imports", on_delete: :nullify
  add_foreign_key "atua_expenses", "tenants"
  add_foreign_key "atua_imports", "tenants"
  add_foreign_key "atua_manifest_documents", "atua_imports", on_delete: :nullify
  add_foreign_key "atua_manifest_documents", "tenants"
  add_foreign_key "atua_manifests", "atua_imports", on_delete: :nullify
  add_foreign_key "atua_manifests", "tenants"
  add_foreign_key "atua_manifests", "users", column: "empty_leg_disregarded_by_id"
  add_foreign_key "atua_sessions", "tenants"
  add_foreign_key "atua_toll_vouchers", "atua_imports", on_delete: :nullify
  add_foreign_key "atua_toll_vouchers", "tenants"
  add_foreign_key "atua_transport_document_manifests", "atua_imports", on_delete: :nullify
  add_foreign_key "atua_transport_document_manifests", "tenants"
  add_foreign_key "atua_transport_documents", "atua_imports", on_delete: :nullify
  add_foreign_key "atua_transport_documents", "atua_transport_documents", column: "complemented_transport_document_id", on_delete: :nullify
  add_foreign_key "atua_transport_documents", "macro_regions", column: "origin_macro_region_id", on_delete: :nullify
  add_foreign_key "atua_transport_documents", "product_groups"
  add_foreign_key "atua_transport_documents", "route_distances", on_delete: :nullify
  add_foreign_key "atua_transport_documents", "tenants"
  add_foreign_key "atua_transport_documents", "users", column: "empty_leg_disregarded_by_id"
  add_foreign_key "atua_transport_documents", "users", column: "fiscal_cancellation_recorded_by_id"
  add_foreign_key "atua_vehicles", "atua_imports", on_delete: :nullify
  add_foreign_key "atua_vehicles", "tenants"
  add_foreign_key "cargo_shipment_versions", "tenants", on_delete: :cascade
  add_foreign_key "cargo_shipment_versions", "users", column: "whodunnit", on_delete: :nullify
  add_foreign_key "cargo_shipments", "cities", column: "origin_city_id"
  add_foreign_key "cargo_shipments", "employees"
  add_foreign_key "cargo_shipments", "employees", column: "negotiator_id"
  add_foreign_key "cargo_shipments", "employees", column: "operator_id"
  add_foreign_key "cargo_shipments", "tenants"
  add_foreign_key "cargo_shipments", "truck_groups"
  add_foreign_key "cargo_shipments", "users", column: "created_by_id"
  add_foreign_key "cities", "macro_regions", on_delete: :nullify
  add_foreign_key "cities", "tenants"
  add_foreign_key "commission_rules", "customer_groups"
  add_foreign_key "commission_rules", "tenants"
  add_foreign_key "copilot_contacts", "drivers"
  add_foreign_key "copilot_contacts", "employees"
  add_foreign_key "copilot_contacts", "tenants"
  add_foreign_key "copilot_conversations", "copilot_contacts", column: "contact_id"
  add_foreign_key "copilot_conversations", "tenants"
  add_foreign_key "copilot_faqs", "tenants"
  add_foreign_key "copilot_messages", "copilot_conversations", column: "conversation_id"
  add_foreign_key "copilot_messages", "tenants"
  add_foreign_key "copilot_messages", "whatsapp_messages", on_delete: :cascade
  add_foreign_key "customer_groups", "tenants"
  add_foreign_key "disciplinary_actions", "employees"
  add_foreign_key "disciplinary_actions", "tenants"
  add_foreign_key "distance_adjustments", "tenants"
  add_foreign_key "drivers", "tenants"
  add_foreign_key "emergency_contacts", "employees"
  add_foreign_key "emergency_contacts", "tenants"
  add_foreign_key "employees", "drivers"
  add_foreign_key "employees", "job_positions"
  add_foreign_key "employees", "tenants"
  add_foreign_key "employees", "workshop_employees"
  add_foreign_key "empty_leg_reviews", "tenants"
  add_foreign_key "empty_leg_reviews", "users", on_delete: :nullify
  add_foreign_key "empty_leg_transport_documents", "empty_legs", on_delete: :cascade
  add_foreign_key "empty_leg_transport_documents", "tenants"
  add_foreign_key "empty_legs", "locations", column: "destination_id"
  add_foreign_key "empty_legs", "locations", column: "origin_id"
  add_foreign_key "empty_legs", "road_routes"
  add_foreign_key "empty_legs", "tenants"
  add_foreign_key "evolution_accounts", "tenants"
  add_foreign_key "evolution_instances", "tenants"
  add_foreign_key "excluded_drivers", "tenants"
  add_foreign_key "excluded_issuers", "tenants"
  add_foreign_key "export_plants", "customer_groups"
  add_foreign_key "export_plants", "tenants"
  add_foreign_key "export_shipments", "employees"
  add_foreign_key "export_shipments", "tenants"
  add_foreign_key "export_shipments", "users", column: "created_by_id"
  add_foreign_key "export_shortcuts", "customer_groups"
  add_foreign_key "export_shortcuts", "tenants"
  add_foreign_key "freight_expenses", "anticipation_rates"
  add_foreign_key "freight_expenses", "atua_transport_documents", column: "transport_document_id"
  add_foreign_key "freight_expenses", "commission_rules"
  add_foreign_key "freight_expenses", "insurance_rates"
  add_foreign_key "freight_expenses", "tenants"
  add_foreign_key "freight_expenses", "tonnage_rates"
  add_foreign_key "freight_expenses", "truck_groups"
  add_foreign_key "freight_split_rules", "customer_groups"
  add_foreign_key "freight_split_rules", "tenants"
  add_foreign_key "freight_splits", "atua_transport_documents", column: "transport_document_id"
  add_foreign_key "freight_splits", "freight_split_rules"
  add_foreign_key "freight_splits", "tenants"
  add_foreign_key "gallery_folders", "gallery_folders", column: "parent_id"
  add_foreign_key "gallery_folders", "tenants"
  add_foreign_key "gallery_items", "gallery_folders", column: "folder_id"
  add_foreign_key "gallery_items", "tenants"
  add_foreign_key "gallery_items", "users", column: "uploaded_by_id"
  add_foreign_key "holidays", "tenants"
  add_foreign_key "insurance_rates", "tenants"
  add_foreign_key "job_positions", "tenants"
  add_foreign_key "life_insurance_policies", "tenants"
  add_foreign_key "life_insurances", "employees"
  add_foreign_key "life_insurances", "life_insurance_policies"
  add_foreign_key "life_insurances", "tenants"
  add_foreign_key "macro_regions", "tenants"
  add_foreign_key "maintenance_order_items", "maintenance_orders"
  add_foreign_key "maintenance_order_items", "tenants"
  add_foreign_key "maintenance_order_labors", "maintenance_orders"
  add_foreign_key "maintenance_order_labors", "tenants"
  add_foreign_key "maintenance_order_labors", "workshop_employees"
  add_foreign_key "maintenance_order_mechanics", "maintenance_orders"
  add_foreign_key "maintenance_order_mechanics", "tenants"
  add_foreign_key "maintenance_order_mechanics", "workshop_employees"
  add_foreign_key "maintenance_order_parts", "maintenance_orders"
  add_foreign_key "maintenance_order_parts", "maintenance_parts"
  add_foreign_key "maintenance_order_parts", "tenants"
  add_foreign_key "maintenance_order_services", "maintenance_orders"
  add_foreign_key "maintenance_order_services", "maintenance_services"
  add_foreign_key "maintenance_order_services", "suppliers"
  add_foreign_key "maintenance_order_services", "tenants"
  add_foreign_key "maintenance_order_signatures", "maintenance_orders"
  add_foreign_key "maintenance_order_signatures", "tenants"
  add_foreign_key "maintenance_order_signatures", "users", column: "signed_by_id"
  add_foreign_key "maintenance_order_signatures", "workshop_employees"
  add_foreign_key "maintenance_orders", "tenants"
  add_foreign_key "maintenance_orders", "users", column: "opened_by_id"
  add_foreign_key "maintenance_orders", "users", column: "posted_by_id"
  add_foreign_key "maintenance_orders", "workshop_employees", column: "responsible_employee_id"
  add_foreign_key "maintenance_orders", "workshop_employees", column: "supervisor_id"
  add_foreign_key "maintenance_part_movements", "maintenance_order_parts"
  add_foreign_key "maintenance_part_movements", "maintenance_orders"
  add_foreign_key "maintenance_part_movements", "maintenance_parts"
  add_foreign_key "maintenance_part_movements", "suppliers"
  add_foreign_key "maintenance_part_movements", "tenants"
  add_foreign_key "maintenance_part_movements", "users", column: "created_by_id"
  add_foreign_key "maintenance_parts", "tenants"
  add_foreign_key "maintenance_services", "tenants"
  add_foreign_key "medical_certificates", "employees"
  add_foreign_key "medical_certificates", "tenants"
  add_foreign_key "open_ai_accounts", "tenants"
  add_foreign_key "own_fleets", "tenants"
  add_foreign_key "product_groups", "product_groups", column: "parent_id"
  add_foreign_key "product_groups", "tenants"
  add_foreign_key "r2_accounts", "tenants"
  add_foreign_key "resources", "resource_groups"
  add_foreign_key "revenue_goals", "customer_groups"
  add_foreign_key "revenue_goals", "macro_regions", on_delete: :cascade
  add_foreign_key "revenue_goals", "tenants"
  add_foreign_key "revenue_goals", "truck_groups", on_delete: :cascade
  add_foreign_key "revenue_projection_daily_totals", "tenants"
  add_foreign_key "revenue_projection_day_forecasts", "tenants"
  add_foreign_key "revenue_projection_day_notes", "tenants"
  add_foreign_key "revenue_projection_day_notes", "users"
  add_foreign_key "revenue_projection_factors", "tenants"
  add_foreign_key "revenue_projection_month_factors", "tenants"
  add_foreign_key "revenue_projection_snapshots", "tenants"
  add_foreign_key "risk_assessments", "employees"
  add_foreign_key "risk_assessments", "tenants"
  add_foreign_key "road_routes", "locations", column: "destination_id"
  add_foreign_key "road_routes", "locations", column: "origin_id"
  add_foreign_key "route_distances", "tenants"
  add_foreign_key "suppliers", "tenants"
  add_foreign_key "time_card_days", "employees"
  add_foreign_key "time_card_days", "tenants"
  add_foreign_key "time_card_days", "time_cards", on_delete: :cascade
  add_foreign_key "time_cards", "employees"
  add_foreign_key "time_cards", "tenants"
  add_foreign_key "tomtom_accounts", "tenants"
  add_foreign_key "tonnage_rates", "customer_groups"
  add_foreign_key "tonnage_rates", "tenants"
  add_foreign_key "tonnage_rates", "tonnage_rates", column: "copied_from_id"
  add_foreign_key "truck_group_fuel_rates", "truck_groups", on_delete: :cascade
  add_foreign_key "truck_group_plates", "truck_groups", on_delete: :cascade
  add_foreign_key "truck_groups", "tenants"
  add_foreign_key "users", "tenants"
  add_foreign_key "vacations", "employees"
  add_foreign_key "vacations", "tenants"
  add_foreign_key "vehicle_component_changes", "atua_expenses", on_delete: :cascade
  add_foreign_key "vehicle_component_changes", "tenants"
  add_foreign_key "vehicle_component_changes", "users", column: "created_by_id"
  add_foreign_key "vehicle_positions", "tenants"
  add_foreign_key "vehicle_stops", "tenants"
  add_foreign_key "vehicle_stops", "users", column: "adjusted_by_id", on_delete: :nullify
  add_foreign_key "whatsapp_devices", "tenants"
  add_foreign_key "whatsapp_devices", "users"
  add_foreign_key "whatsapp_messages", "evolution_instances"
  add_foreign_key "whatsapp_messages", "tenants"
  add_foreign_key "whatsapp_messages", "whatsapp_devices", column: "device_id"
  add_foreign_key "work_schedule_days", "cities", on_delete: :nullify
  add_foreign_key "work_schedule_days", "employees"
  add_foreign_key "work_schedule_days", "medical_certificates", on_delete: :nullify
  add_foreign_key "work_schedule_days", "tenants"
  add_foreign_key "workshop_employees", "tenants"
end
