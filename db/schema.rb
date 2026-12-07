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

ActiveRecord::Schema[8.1].define(version: 2026_12_01_000001) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"

  create_table "active_storage_attachments", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.bigint "record_id", null: false
    t.string "record_type", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.string "content_type"
    t.datetime "created_at", null: false
    t.string "filename", null: false
    t.string "key", null: false
    t.text "metadata"
    t.string "service_name", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "activity_logs", force: :cascade do |t|
    t.string "action", null: false
    t.datetime "created_at", null: false
    t.string "ip_address"
    t.jsonb "metadata", default: {}, null: false
    t.bigint "organization_id", null: false
    t.integer "resource_id"
    t.string "resource_name"
    t.string "resource_type"
    t.bigint "user_id"
    t.index ["action"], name: "index_activity_logs_on_action"
    t.index ["organization_id", "created_at"], name: "index_activity_logs_on_organization_id_and_created_at"
    t.index ["organization_id"], name: "index_activity_logs_on_organization_id"
    t.index ["resource_type", "resource_id"], name: "index_activity_logs_on_resource_type_and_resource_id"
    t.index ["user_id"], name: "index_activity_logs_on_user_id"
  end

  create_table "api_keys", force: :cascade do |t|
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "expires_at"
    t.string "key_digest", null: false
    t.datetime "last_used_at"
    t.string "name", null: false
    t.bigint "organization_id", null: false
    t.string "scopes", default: [], array: true
    t.datetime "updated_at", null: false
    t.string "key_hint"
    t.index ["key_hint"], name: "index_api_keys_on_key_hint"
    t.index ["organization_id", "active"], name: "index_api_keys_on_organization_id_and_active"
    t.index ["organization_id"], name: "index_api_keys_on_organization_id"
  end

  create_table "asset_documents", force: :cascade do |t|
    t.bigint "asset_id", null: false
    t.bigint "user_id", null: false
    t.string "description"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["asset_id"], name: "index_asset_documents_on_asset_id"
    t.index ["user_id"], name: "index_asset_documents_on_user_id"
  end

  create_table "asset_downtimes", force: :cascade do |t|
    t.bigint "organization_id", null: false
    t.bigint "asset_id", null: false
    t.datetime "started_at", null: false
    t.datetime "ended_at"
    t.string "reason"
    t.bigint "started_by_id"
    t.bigint "ended_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["asset_id", "started_at"], name: "index_asset_downtimes_on_asset_id_and_started_at"
    t.index ["asset_id"], name: "index_asset_downtimes_on_asset_id"
    t.index ["asset_id"], name: "index_asset_downtimes_one_open_per_asset", unique: true, where: "(ended_at IS NULL)"
    t.index ["ended_by_id"], name: "index_asset_downtimes_on_ended_by_id"
    t.index ["organization_id"], name: "index_asset_downtimes_on_organization_id"
    t.index ["started_by_id"], name: "index_asset_downtimes_on_started_by_id"
  end

  create_table "assets", force: :cascade do |t|
    t.string "asset_tag"
    t.datetime "created_at", null: false
    t.jsonb "custom_fields", default: {}, null: false
    t.datetime "discarded_at"
    t.bigint "location_id"
    t.string "name", null: false
    t.bigint "organization_id", null: false
    t.string "serial_number"
    t.string "status", default: "operational", null: false
    t.datetime "updated_at", null: false
    t.string "public_code", null: false
    t.date "warranty_expires_on"
    t.date "warranty_alerted_on"
    t.string "barcode"
    t.index "organization_id, lower((barcode)::text)", name: "index_assets_on_org_and_lower_barcode", unique: true, where: "((barcode IS NOT NULL) AND (discarded_at IS NULL))"
    t.index ["asset_tag"], name: "index_assets_on_asset_tag"
    t.index ["custom_fields"], name: "index_assets_on_custom_fields", using: :gin
    t.index ["discarded_at"], name: "index_assets_on_discarded_at"
    t.index ["location_id"], name: "index_assets_on_location_id"
    t.index ["organization_id", "status"], name: "index_assets_on_organization_id_and_status"
    t.index ["organization_id", "warranty_expires_on"], name: "index_assets_on_organization_and_warranty", where: "(warranty_expires_on IS NOT NULL)"
    t.index ["organization_id"], name: "index_assets_on_organization_id"
    t.index ["public_code"], name: "index_assets_on_public_code", unique: true
    t.index ["serial_number"], name: "index_assets_on_serial_number"
  end

  create_table "attachments", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "description"
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.bigint "work_order_id", null: false
    t.string "client_id"
    t.index ["user_id"], name: "index_attachments_on_user_id"
    t.index ["work_order_id", "client_id"], name: "index_attachments_on_work_order_and_client_id", unique: true, where: "(client_id IS NOT NULL)"
    t.index ["work_order_id"], name: "index_attachments_on_work_order_id"
  end

  create_table "comments", force: :cascade do |t|
    t.text "body", null: false
    t.bigint "commentable_id", null: false
    t.string "commentable_type", null: false
    t.datetime "created_at", null: false
    t.boolean "internal", default: false, null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.string "client_id"
    t.index ["commentable_type", "commentable_id", "client_id"], name: "index_comments_on_commentable_and_client_id", unique: true, where: "(client_id IS NOT NULL)"
    t.index ["commentable_type", "commentable_id"], name: "index_comments_on_commentable"
    t.index ["commentable_type", "commentable_id"], name: "index_comments_on_commentable_type_and_commentable_id"
    t.index ["user_id"], name: "index_comments_on_user_id"
  end

  create_table "custom_fields", force: :cascade do |t|
    t.bigint "organization_id", null: false
    t.string "entity", null: false
    t.string "key", null: false
    t.string "label", null: false
    t.string "kind", null: false
    t.jsonb "options", default: [], null: false
    t.boolean "required", default: false, null: false
    t.boolean "in_list", default: false, null: false
    t.boolean "active", default: true, null: false
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["organization_id", "entity", "key"], name: "index_custom_fields_on_organization_id_and_entity_and_key", unique: true
    t.index ["organization_id"], name: "index_custom_fields_on_organization_id"
  end

  create_table "iot_alerts", force: :cascade do |t|
    t.datetime "acknowledged_at"
    t.bigint "acknowledged_by_id"
    t.bigint "asset_id", null: false
    t.datetime "created_at", null: false
    t.bigint "iot_rule_id", null: false
    t.string "metric_name", null: false
    t.text "notes"
    t.string "operator", null: false
    t.datetime "resolved_at"
    t.bigint "sensor_reading_id", null: false
    t.integer "status", default: 0, null: false
    t.decimal "threshold", precision: 15, scale: 6, null: false
    t.decimal "triggered_value", precision: 15, scale: 6, null: false
    t.datetime "updated_at", null: false
    t.bigint "work_order_id"
    t.index ["acknowledged_by_id"], name: "index_iot_alerts_on_acknowledged_by_id"
    t.index ["asset_id", "created_at"], name: "index_iot_alerts_on_asset_id_and_created_at"
    t.index ["asset_id", "status"], name: "index_iot_alerts_on_asset_id_and_status"
    t.index ["asset_id"], name: "index_iot_alerts_on_asset_id"
    t.index ["created_at"], name: "index_iot_alerts_on_created_at"
    t.index ["iot_rule_id", "status"], name: "index_iot_alerts_on_iot_rule_id_and_status"
    t.index ["iot_rule_id"], name: "index_iot_alerts_on_iot_rule_id"
    t.index ["sensor_reading_id"], name: "index_iot_alerts_on_sensor_reading_id"
    t.index ["work_order_id"], name: "index_iot_alerts_on_work_order_id"
  end

  create_table "iot_rules", force: :cascade do |t|
    t.bigint "asset_id", null: false
    t.integer "assigned_to_id"
    t.boolean "auto_create_wo", default: true, null: false
    t.datetime "breach_started_at"
    t.integer "cooldown_minutes", default: 60
    t.datetime "created_at", null: false
    t.integer "created_by_id"
    t.text "description"
    t.datetime "last_triggered_at"
    t.datetime "last_wo_created_at"
    t.string "metric_name", null: false
    t.string "name", null: false
    t.integer "operator", default: 0, null: false
    t.bigint "organization_id", null: false
    t.integer "status", default: 0, null: false
    t.integer "sustained_duration_seconds"
    t.decimal "threshold", precision: 15, scale: 6, null: false
    t.decimal "threshold_max", precision: 15, scale: 6
    t.integer "times_acknowledged", default: 0, null: false
    t.integer "trigger_count", default: 0, null: false
    t.string "unit"
    t.datetime "updated_at", null: false
    t.text "wo_description_template"
    t.integer "wo_priority", default: 1, null: false
    t.string "wo_title_template"
    t.index ["asset_id"], name: "index_iot_rules_on_asset_id"
    t.index ["organization_id"], name: "index_iot_rules_on_organization_id"
  end

  create_table "locations", force: :cascade do |t|
    t.string "ancestry"
    t.datetime "created_at", null: false
    t.string "location_type", default: "site", null: false
    t.string "name", null: false
    t.bigint "organization_id", null: false
    t.jsonb "settings", default: {}, null: false
    t.datetime "updated_at", null: false
    t.index ["ancestry"], name: "index_locations_on_ancestry"
    t.index ["organization_id", "name"], name: "index_locations_on_organization_id_and_name"
    t.index ["organization_id"], name: "index_locations_on_organization_id"
  end

  create_table "meter_readings", force: :cascade do |t|
    t.bigint "meter_id", null: false
    t.bigint "recorded_by_id"
    t.decimal "value", precision: 14, scale: 2, null: false
    t.datetime "recorded_at", null: false
    t.integer "source", default: 0, null: false
    t.boolean "reset", default: false, null: false
    t.text "note"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["meter_id", "recorded_at"], name: "index_meter_readings_on_meter_id_and_recorded_at"
    t.index ["meter_id"], name: "index_meter_readings_on_meter_id"
    t.index ["recorded_by_id"], name: "index_meter_readings_on_recorded_by_id"
  end

  create_table "meters", force: :cascade do |t|
    t.bigint "organization_id", null: false
    t.bigint "asset_id", null: false
    t.string "name", null: false
    t.string "unit", null: false
    t.decimal "reading", precision: 14, scale: 2, default: "0.0", null: false
    t.datetime "last_reading_at"
    t.string "sensor_metric"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["asset_id", "name"], name: "index_meters_on_asset_id_and_name", unique: true
    t.index ["asset_id", "sensor_metric"], name: "index_meters_on_asset_id_and_sensor_metric", unique: true, where: "(sensor_metric IS NOT NULL)"
    t.index ["asset_id"], name: "index_meters_on_asset_id"
    t.index ["organization_id"], name: "index_meters_on_organization_id"
  end

  create_table "organizations", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.jsonb "settings", default: {}, null: false
    t.string "subdomain", null: false
    t.datetime "updated_at", null: false
    t.jsonb "email_settings", default: {}, null: false
    t.jsonb "chat_settings", default: {}, null: false
    t.jsonb "directory_settings", default: {}, null: false
    t.jsonb "plugin_settings", default: {}, null: false
    t.jsonb "ai_settings", default: {}, null: false
    t.index ["settings"], name: "index_organizations_on_settings", using: :gin
    t.index ["subdomain"], name: "index_organizations_on_subdomain", unique: true
  end

  create_table "parts", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "location_id"
    t.string "name", null: false
    t.bigint "organization_id", null: false
    t.decimal "quantity_on_hand", precision: 10, scale: 2, default: "0.0", null: false
    t.decimal "reorder_point", precision: 10, scale: 2, default: "0.0", null: false
    t.string "sku"
    t.string "unit", default: "each"
    t.datetime "updated_at", null: false
    t.decimal "unit_cost", precision: 10, scale: 2
    t.jsonb "custom_values", default: {}, null: false
    t.index "organization_id, lower((sku)::text)", name: "index_parts_on_organization_id_and_lower_sku", unique: true, where: "(sku IS NOT NULL)"
    t.index ["location_id"], name: "index_parts_on_location_id"
    t.index ["organization_id", "name"], name: "index_parts_on_organization_id_and_name"
    t.index ["organization_id"], name: "index_parts_on_organization_id"
  end

  create_table "pm_executions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "generated_at"
    t.text "notes"
    t.bigint "preventive_maintenance_id", null: false
    t.date "scheduled_date", null: false
    t.text "skip_reason"
    t.integer "status", default: 0, null: false
    t.datetime "updated_at", null: false
    t.bigint "work_order_id"
    t.index ["preventive_maintenance_id"], name: "index_pm_executions_on_preventive_maintenance_id"
    t.index ["scheduled_date"], name: "index_pm_executions_on_scheduled_date"
    t.index ["status"], name: "index_pm_executions_on_status"
    t.index ["work_order_id"], name: "index_pm_executions_on_work_order_id"
  end

  create_table "preventive_maintenances", force: :cascade do |t|
    t.bigint "asset_id", null: false
    t.bigint "assigned_to_id"
    t.datetime "created_at", null: false
    t.text "description"
    t.date "end_date"
    t.decimal "estimated_hours", precision: 6, scale: 2
    t.integer "frequency_type", default: 0, null: false
    t.string "frequency_unit", default: "days"
    t.integer "frequency_value", default: 30, null: false
    t.datetime "last_run_at"
    t.string "name", null: false
    t.datetime "next_due_at"
    t.bigint "organization_id", null: false
    t.integer "priority", default: 2, null: false
    t.date "start_date"
    t.integer "status", default: 0, null: false
    t.jsonb "template", default: {}, null: false
    t.integer "times_completed", default: 0, null: false
    t.integer "times_generated", default: 0, null: false
    t.integer "times_skipped", default: 0, null: false
    t.datetime "updated_at", null: false
    t.bigint "meter_id"
    t.decimal "next_due_reading", precision: 14, scale: 2
    t.index ["asset_id"], name: "index_preventive_maintenances_on_asset_id"
    t.index ["assigned_to_id"], name: "index_preventive_maintenances_on_assigned_to_id"
    t.index ["meter_id"], name: "index_preventive_maintenances_on_meter_id"
    t.index ["next_due_at"], name: "index_preventive_maintenances_on_next_due_at"
    t.index ["organization_id", "status"], name: "index_preventive_maintenances_on_organization_id_and_status"
    t.index ["organization_id"], name: "index_preventive_maintenances_on_organization_id"
    t.index ["status"], name: "index_preventive_maintenances_on_status"
  end

  create_table "purchase_order_lines", force: :cascade do |t|
    t.bigint "purchase_order_id", null: false
    t.bigint "part_id", null: false
    t.decimal "quantity", precision: 10, scale: 2, null: false
    t.decimal "unit_cost", precision: 10, scale: 2
    t.decimal "quantity_received", precision: 10, scale: 2, default: "0.0", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["part_id"], name: "index_purchase_order_lines_on_part_id"
    t.index ["purchase_order_id"], name: "index_purchase_order_lines_on_purchase_order_id"
  end

  create_table "purchase_orders", force: :cascade do |t|
    t.bigint "organization_id", null: false
    t.string "number", null: false
    t.string "status", default: "requested", null: false
    t.bigint "vendor_id"
    t.bigint "requested_by_id"
    t.bigint "decided_by_id"
    t.text "reason"
    t.text "rejection_reason"
    t.text "notes"
    t.string "supplier_reference"
    t.date "expected_on"
    t.datetime "decided_at"
    t.datetime "ordered_at"
    t.datetime "received_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["decided_by_id"], name: "index_purchase_orders_on_decided_by_id"
    t.index ["organization_id", "number"], name: "index_purchase_orders_on_organization_id_and_number", unique: true
    t.index ["organization_id", "status"], name: "index_purchase_orders_on_organization_id_and_status"
    t.index ["organization_id"], name: "index_purchase_orders_on_organization_id"
    t.index ["requested_by_id"], name: "index_purchase_orders_on_requested_by_id"
    t.index ["vendor_id"], name: "index_purchase_orders_on_vendor_id"
  end

  create_table "push_subscriptions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.text "endpoint", null: false
    t.string "p256dh", null: false
    t.string "auth", null: false
    t.string "user_agent"
    t.datetime "last_sent_at"
    t.integer "failures", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["endpoint"], name: "index_push_subscriptions_on_endpoint", unique: true
    t.index ["user_id"], name: "index_push_subscriptions_on_user_id"
  end

  create_table "sample_records", force: :cascade do |t|
    t.bigint "organization_id", null: false
    t.string "record_type", null: false
    t.bigint "record_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["organization_id"], name: "index_sample_records_on_organization_id"
    t.index ["record_type", "record_id"], name: "index_sample_records_on_record_type_and_record_id", unique: true
  end

  create_table "saved_reports", force: :cascade do |t|
    t.bigint "organization_id", null: false
    t.bigint "user_id", null: false
    t.string "name", null: false
    t.string "report", null: false
    t.string "period", default: "last_30_days", null: false
    t.jsonb "filters", default: {}, null: false
    t.integer "send_on"
    t.bigint "recipient_ids", default: [], null: false, array: true
    t.date "last_sent_on"
    t.datetime "last_sent_at"
    t.text "last_error"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "organization_id, report, lower((name)::text)", name: "index_saved_reports_on_org_report_and_lower_name", unique: true
    t.index ["organization_id"], name: "index_saved_reports_on_organization_id"
    t.index ["user_id"], name: "index_saved_reports_on_user_id"
  end

  create_table "sensor_aggregates", force: :cascade do |t|
    t.bigint "asset_id", null: false
    t.decimal "avg_value", precision: 15, scale: 6
    t.datetime "created_at", null: false
    t.decimal "max_value", precision: 15, scale: 6
    t.string "metric_name", null: false
    t.decimal "min_value", precision: 15, scale: 6
    t.datetime "period_start", null: false
    t.integer "period_type", default: 0, null: false
    t.integer "reading_count", default: 0
    t.datetime "updated_at", null: false
    t.index ["asset_id", "metric_name", "period_start", "period_type"], name: "idx_sensor_aggregates_unique", unique: true
    t.index ["asset_id"], name: "index_sensor_aggregates_on_asset_id"
  end

  create_table "sensor_anomalies", force: :cascade do |t|
    t.datetime "acknowledged_at"
    t.bigint "acknowledged_by_id"
    t.bigint "asset_id", null: false
    t.integer "baseline_count", null: false
    t.datetime "created_at", null: false
    t.string "metric_name", null: false
    t.text "notes"
    t.bigint "organization_id", null: false
    t.datetime "recorded_at", null: false
    t.decimal "score", precision: 10, scale: 2, null: false
    t.integer "status", default: 0, null: false
    t.string "unit"
    t.datetime "updated_at", null: false
    t.decimal "usual_high", precision: 15, scale: 6, null: false
    t.decimal "usual_low", precision: 15, scale: 6, null: false
    t.decimal "usual_middle", precision: 15, scale: 6, null: false
    t.decimal "value", precision: 15, scale: 6, null: false
    t.index ["acknowledged_by_id"], name: "index_sensor_anomalies_on_acknowledged_by_id"
    t.index ["asset_id", "metric_name", "created_at"], name: "idx_sensor_anomalies_sensor"
    t.index ["asset_id"], name: "index_sensor_anomalies_on_asset_id"
    t.index ["organization_id", "status", "created_at"], name: "idx_sensor_anomalies_company_status"
    t.index ["organization_id"], name: "index_sensor_anomalies_on_organization_id"
  end

  create_table "sensor_readings", force: :cascade do |t|
    t.bigint "asset_id", null: false
    t.datetime "created_at", null: false
    t.string "device_id"
    t.string "device_name"
    t.string "metric_name", null: false
    t.bigint "organization_id"
    t.integer "quality", default: 0, null: false
    t.jsonb "raw_payload", default: {}, null: false
    t.datetime "received_at"
    t.datetime "recorded_at", null: false
    t.integer "source", default: 1, null: false
    t.string "unit"
    t.datetime "updated_at", null: false
    t.decimal "value", precision: 15, scale: 6, null: false
    t.index ["asset_id", "metric_name", "recorded_at"], name: "idx_on_asset_id_metric_name_recorded_at_02b856e6bf"
    t.index ["asset_id"], name: "index_sensor_readings_on_asset_id"
    t.index ["organization_id", "recorded_at"], name: "index_sensor_readings_on_organization_id_and_recorded_at"
    t.index ["organization_id"], name: "index_sensor_readings_on_organization_id"
    t.index ["recorded_at"], name: "index_sensor_readings_on_recorded_at"
  end

  create_table "site_memberships", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "site_id", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["site_id"], name: "index_site_memberships_on_site_id"
    t.index ["user_id", "site_id"], name: "index_site_memberships_on_user_id_and_site_id", unique: true
    t.index ["user_id"], name: "index_site_memberships_on_user_id"
  end

  create_table "user_sessions", force: :cascade do |t|
    t.bigint "user_id", null: false
    t.string "sid", null: false
    t.string "jti", null: false
    t.string "user_agent"
    t.string "ip_address"
    t.datetime "last_active_at", null: false
    t.datetime "expires_at", null: false
    t.datetime "revoked_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["sid"], name: "index_user_sessions_on_sid", unique: true
    t.index ["user_id"], name: "index_user_sessions_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "current_sign_in_at"
    t.string "current_sign_in_ip"
    t.string "email", default: "", null: false
    t.string "encrypted_password", default: "", null: false
    t.string "first_name"
    t.datetime "invitation_accepted_at"
    t.datetime "invitation_sent_at"
    t.string "invitation_token_digest"
    t.bigint "invited_by_id"
    t.string "jti", null: false
    t.string "last_name"
    t.datetime "last_sign_in_at"
    t.string "last_sign_in_ip"
    t.bigint "organization_id", null: false
    t.string "phone"
    t.datetime "remember_created_at"
    t.datetime "reset_password_sent_at"
    t.string "reset_password_token"
    t.string "role", default: "technician", null: false
    t.integer "sign_in_count", default: 0, null: false
    t.datetime "updated_at", null: false
    t.string "job_title"
    t.string "department"
    t.datetime "deactivated_at"
    t.decimal "hourly_rate", precision: 8, scale: 2
    t.jsonb "notification_preferences", default: {}, null: false
    t.text "otp_secret_ciphertext"
    t.datetime "otp_enabled_at"
    t.bigint "otp_last_step"
    t.text "otp_recovery_digests", default: [], null: false, array: true
    t.integer "otp_failed_attempts", default: 0, null: false
    t.datetime "otp_locked_until"
    t.integer "failed_attempts", default: 0, null: false
    t.datetime "locked_at"
    t.string "locale"
    t.string "identity_provider"
    t.string "external_id"
    t.datetime "directory_synced_at"
    t.string "supabase_sub"
    t.string "sso_role_raw"
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["identity_provider", "external_id"], name: "index_users_on_identity", unique: true, where: "(external_id IS NOT NULL)"
    t.index ["invitation_token_digest"], name: "index_users_on_invitation_token_digest", unique: true
    t.index ["invited_by_id"], name: "index_users_on_invited_by_id"
    t.index ["jti"], name: "index_users_on_jti", unique: true
    t.index ["organization_id", "deactivated_at"], name: "index_users_on_organization_id_and_deactivated_at"
    t.index ["organization_id", "role"], name: "index_users_on_organization_id_and_role"
    t.index ["organization_id"], name: "index_users_on_organization_id"
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
    t.index ["supabase_sub"], name: "index_users_on_supabase_sub", unique: true, where: "(supabase_sub IS NOT NULL)"
  end

  create_table "vendor_contacts", force: :cascade do |t|
    t.bigint "vendor_id", null: false
    t.string "name", null: false
    t.string "role"
    t.string "phone"
    t.string "email"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["vendor_id"], name: "index_vendor_contacts_on_vendor_id"
  end

  create_table "vendors", force: :cascade do |t|
    t.bigint "organization_id", null: false
    t.string "name", null: false
    t.string "category"
    t.string "phone"
    t.string "email"
    t.string "website"
    t.text "address"
    t.text "notes"
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index "organization_id, lower((name)::text)", name: "index_vendors_on_organization_id_and_lower_name", unique: true
    t.index ["organization_id"], name: "index_vendors_on_organization_id"
  end

  create_table "versions", force: :cascade do |t|
    t.datetime "created_at"
    t.string "event", null: false
    t.bigint "item_id", null: false
    t.string "item_type", null: false
    t.text "object"
    t.text "object_changes"
    t.string "whodunnit"
    t.index ["item_type", "item_id"], name: "index_versions_on_item_type_and_item_id"
  end

  create_table "webhook_deliveries", force: :cascade do |t|
    t.bigint "webhook_id", null: false
    t.bigint "organization_id", null: false
    t.string "event_id", null: false
    t.string "event", null: false
    t.jsonb "payload", default: {}, null: false
    t.string "status", default: "pending", null: false
    t.integer "attempts", default: 0, null: false
    t.integer "response_code"
    t.string "response_excerpt"
    t.string "error"
    t.datetime "next_attempt_at"
    t.datetime "delivered_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["event_id"], name: "index_webhook_deliveries_on_event_id"
    t.index ["organization_id"], name: "index_webhook_deliveries_on_organization_id"
    t.index ["webhook_id", "created_at"], name: "index_webhook_deliveries_on_webhook_id_and_created_at"
    t.index ["webhook_id"], name: "index_webhook_deliveries_on_webhook_id"
  end

  create_table "webhooks", force: :cascade do |t|
    t.bigint "organization_id", null: false
    t.bigint "created_by_id"
    t.string "name", null: false
    t.string "url", null: false
    t.text "secret_ciphertext"
    t.string "events", default: [], null: false, array: true
    t.boolean "active", default: true, null: false
    t.integer "consecutive_failures", default: 0, null: false
    t.datetime "disabled_at"
    t.string "disabled_reason"
    t.datetime "last_delivery_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_by_id"], name: "index_webhooks_on_created_by_id"
    t.index ["organization_id"], name: "index_webhooks_on_organization_id"
  end

  create_table "work_order_parts", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "part_id", null: false
    t.integer "quantity_used", default: 1, null: false
    t.decimal "unit_cost", precision: 10, scale: 2
    t.datetime "updated_at", null: false
    t.bigint "work_order_id", null: false
    t.index ["part_id"], name: "index_work_order_parts_on_part_id"
    t.index ["work_order_id", "part_id"], name: "index_work_order_parts_on_work_order_id_and_part_id"
    t.index ["work_order_id"], name: "index_work_order_parts_on_work_order_id"
  end

  create_table "work_orders", force: :cascade do |t|
    t.decimal "actual_hours", precision: 6, scale: 2
    t.bigint "asset_id"
    t.bigint "assignee_id"
    t.text "cancellation_reason"
    t.jsonb "checklist", default: [], null: false
    t.datetime "completed_at"
    t.text "completion_notes"
    t.datetime "created_at", null: false
    t.text "description"
    t.datetime "due_date"
    t.decimal "estimated_hours", precision: 6, scale: 2
    t.bigint "iot_alert_id"
    t.bigint "iot_rule_id"
    t.decimal "labor_cost", precision: 10, scale: 2, default: "0.0", null: false
    t.bigint "organization_id", null: false
    t.decimal "parts_cost", precision: 10, scale: 2, default: "0.0", null: false
    t.bigint "preventive_maintenance_id"
    t.string "priority", default: "medium", null: false
    t.string "public_token"
    t.text "rejection_reason"
    t.string "requester_email"
    t.bigint "requester_id"
    t.string "requester_name"
    t.datetime "started_at"
    t.string "status", default: "open", null: false
    t.string "title", null: false
    t.datetime "updated_at", null: false
    t.datetime "verified_at"
    t.bigint "verified_by_id"
    t.string "work_order_number"
    t.decimal "labor_rate", precision: 8, scale: 2
    t.bigint "vendor_id"
    t.decimal "vendor_cost", precision: 10, scale: 2, default: "0.0", null: false
    t.string "vendor_reference"
    t.bigint "approved_by_id"
    t.datetime "approved_at"
    t.decimal "approved_cost", precision: 12, scale: 2
    t.datetime "approval_requested_at"
    t.jsonb "custom_values", default: {}, null: false
    t.index ["approved_by_id"], name: "index_work_orders_on_approved_by_id"
    t.index ["asset_id", "created_at"], name: "index_work_orders_on_asset_id_and_created_at"
    t.index ["asset_id"], name: "index_work_orders_on_asset_id"
    t.index ["assignee_id", "status"], name: "index_work_orders_on_assignee_id_and_status"
    t.index ["assignee_id"], name: "index_work_orders_on_assignee_id"
    t.index ["completed_at"], name: "index_work_orders_on_completed_at"
    t.index ["created_at"], name: "index_work_orders_on_created_at"
    t.index ["due_date"], name: "index_work_orders_on_due_date"
    t.index ["iot_alert_id"], name: "index_work_orders_on_iot_alert_id"
    t.index ["iot_rule_id"], name: "index_work_orders_on_iot_rule_id"
    t.index ["organization_id", "due_date"], name: "index_work_orders_on_organization_id_and_due_date"
    t.index ["organization_id", "priority"], name: "index_work_orders_on_organization_id_and_priority"
    t.index ["organization_id", "status"], name: "index_work_orders_on_organization_id_and_status"
    t.index ["organization_id"], name: "index_work_orders_on_organization_id"
    t.index ["preventive_maintenance_id"], name: "index_work_orders_on_preventive_maintenance_id"
    t.index ["public_token"], name: "index_work_orders_on_public_token", unique: true
    t.index ["requester_id"], name: "index_work_orders_on_requester_id"
    t.index ["vendor_id"], name: "index_work_orders_on_vendor_id"
    t.index ["verified_by_id"], name: "index_work_orders_on_verified_by_id"
    t.index ["work_order_number"], name: "index_work_orders_on_work_order_number", unique: true
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "activity_logs", "organizations"
  add_foreign_key "activity_logs", "users"
  add_foreign_key "api_keys", "organizations"
  add_foreign_key "asset_documents", "assets"
  add_foreign_key "asset_documents", "users"
  add_foreign_key "asset_downtimes", "assets"
  add_foreign_key "asset_downtimes", "organizations"
  add_foreign_key "asset_downtimes", "users", column: "ended_by_id"
  add_foreign_key "asset_downtimes", "users", column: "started_by_id"
  add_foreign_key "assets", "locations"
  add_foreign_key "assets", "organizations"
  add_foreign_key "attachments", "users"
  add_foreign_key "attachments", "work_orders"
  add_foreign_key "comments", "users"
  add_foreign_key "custom_fields", "organizations"
  add_foreign_key "iot_alerts", "assets"
  add_foreign_key "iot_alerts", "iot_rules"
  add_foreign_key "iot_alerts", "sensor_readings"
  add_foreign_key "iot_alerts", "users", column: "acknowledged_by_id"
  add_foreign_key "iot_alerts", "work_orders"
  add_foreign_key "iot_rules", "assets"
  add_foreign_key "iot_rules", "organizations"
  add_foreign_key "iot_rules", "users", column: "assigned_to_id"
  add_foreign_key "iot_rules", "users", column: "created_by_id"
  add_foreign_key "locations", "organizations"
  add_foreign_key "meter_readings", "meters"
  add_foreign_key "meter_readings", "users", column: "recorded_by_id"
  add_foreign_key "meters", "assets"
  add_foreign_key "meters", "organizations"
  add_foreign_key "parts", "locations"
  add_foreign_key "parts", "organizations"
  add_foreign_key "pm_executions", "preventive_maintenances"
  add_foreign_key "pm_executions", "work_orders"
  add_foreign_key "preventive_maintenances", "assets"
  add_foreign_key "preventive_maintenances", "meters"
  add_foreign_key "preventive_maintenances", "organizations"
  add_foreign_key "preventive_maintenances", "users", column: "assigned_to_id"
  add_foreign_key "purchase_order_lines", "parts"
  add_foreign_key "purchase_order_lines", "purchase_orders"
  add_foreign_key "purchase_orders", "organizations"
  add_foreign_key "purchase_orders", "users", column: "decided_by_id"
  add_foreign_key "purchase_orders", "users", column: "requested_by_id"
  add_foreign_key "purchase_orders", "vendors"
  add_foreign_key "push_subscriptions", "users"
  add_foreign_key "sample_records", "organizations"
  add_foreign_key "saved_reports", "organizations"
  add_foreign_key "saved_reports", "users"
  add_foreign_key "sensor_aggregates", "assets"
  add_foreign_key "sensor_anomalies", "assets"
  add_foreign_key "sensor_anomalies", "organizations"
  add_foreign_key "sensor_anomalies", "users", column: "acknowledged_by_id"
  add_foreign_key "sensor_readings", "assets"
  add_foreign_key "sensor_readings", "organizations"
  add_foreign_key "site_memberships", "locations", column: "site_id"
  add_foreign_key "site_memberships", "users"
  add_foreign_key "user_sessions", "users"
  add_foreign_key "users", "organizations"
  add_foreign_key "users", "users", column: "invited_by_id"
  add_foreign_key "vendor_contacts", "vendors"
  add_foreign_key "vendors", "organizations"
  add_foreign_key "webhook_deliveries", "organizations"
  add_foreign_key "webhook_deliveries", "webhooks"
  add_foreign_key "webhooks", "organizations"
  add_foreign_key "webhooks", "users", column: "created_by_id", on_delete: :nullify
  add_foreign_key "work_order_parts", "parts"
  add_foreign_key "work_order_parts", "work_orders"
  add_foreign_key "work_orders", "assets"
  add_foreign_key "work_orders", "iot_alerts"
  add_foreign_key "work_orders", "iot_rules"
  add_foreign_key "work_orders", "organizations"
  add_foreign_key "work_orders", "preventive_maintenances"
  add_foreign_key "work_orders", "users", column: "approved_by_id"
  add_foreign_key "work_orders", "users", column: "assignee_id"
  add_foreign_key "work_orders", "users", column: "requester_id"
  add_foreign_key "work_orders", "users", column: "verified_by_id"
  add_foreign_key "work_orders", "vendors"
end
