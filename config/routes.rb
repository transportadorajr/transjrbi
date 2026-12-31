Rails.application.routes.draw do
  concern :activatable do
    member do
      patch :activate
      patch :deactivate
    end
  end

  constraints subdomain: Transjrbi::ADMIN_SUBDOMAIN do
    namespace :admin, path: '/' do
      get 'login', to: 'sessions#new', as: :login
      resource :session, only: %i[create destroy]

      resources :imports, only: %i[index new create] do
        get :download, on: :member
        post :reprocess, on: :member
      end
      resources :initial_loads, only: %i[new create]
      resources :http_requests, only: %i[index show]
      resources :ip_blocks, only: :index do
        patch :unblock, on: :member
      end
      resources :tenants, only: %i[index new create edit update] do
        resource :device_registration, only: %i[create update]
      end
      resources :resources, only: %i[index new create edit update destroy], concerns: :activatable
      resources :resource_groups, only: %i[index new create edit update destroy]

      constraints ->(request) { Admin::Session.authenticate(request.session[Admin::Authentication::SESSION_TOKEN_KEY]) } do
        mount Flipper::UI.app(Flipper), at: 'flipper', as: :flipper
        mount GoodJob::Engine, at: 'good_job', as: :good_job
      end
      get 'flipper(/*path)', to: redirect('/login', status: 302)
      get 'good_job(/*path)', to: redirect('/login', status: 302)

      root 'imports#index'
    end
  end

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get 'up' => 'health#show', as: :rails_health_check

  get 'manifest' => 'rails/pwa#manifest', as: :pwa_manifest
  get 'service-worker' => 'rails/pwa#service_worker', as: :pwa_service_worker

  constraints subdomain: [Transjrbi::APP_SUBDOMAIN, Transjrbi::LOGISTICS_SUBDOMAIN, Transjrbi::MAINTENANCE_SUBDOMAIN, Transjrbi::HR_SUBDOMAIN,
                          Transjrbi::DOCS_SUBDOMAIN] do
    devise_for :users, controllers: { confirmations: 'users/confirmations', sessions: 'users/sessions' }

    devise_scope :user do
      put 'users/confirmation', to: 'users/confirmations#update'
    end

    resource :password_change, only: %i[edit update]
    resource :account_password, only: %i[edit update]
    resources :r2_files, only: :show, param: :token if R2.disk?
  end

  constraints subdomain: [Transjrbi::APP_SUBDOMAIN, Transjrbi::LOGISTICS_SUBDOMAIN, Transjrbi::MAINTENANCE_SUBDOMAIN] do
    resources :vehicles, only: %i[index show]

    namespace :whatsapp do
      resources :conversations, only: %i[index show]
    end
  end

  constraints subdomain: [Transjrbi::APP_SUBDOMAIN, Transjrbi::MAINTENANCE_SUBDOMAIN] do
    resources :maintenance_orders, except: :destroy do
      member do
        patch :start
        patch :wait_parts
        patch :cancel
        get :finishing
        patch :finish
      end
      resources :parts, controller: 'maintenance_order_parts', only: %i[new create edit update destroy]
      resources :labors, controller: 'maintenance_order_labors', only: %i[new create edit update destroy]
      resources :services, controller: 'maintenance_order_services', only: %i[new create edit update destroy]
      resources :attachments, controller: 'maintenance_order_attachments', only: %i[show destroy]
    end
    resources :maintenance_order_catalog_fields, only: :show, param: :kind, constraints: { kind: /parts|services/ }
    resources :workshop_employees, except: %i[show destroy], concerns: :activatable
    resources :suppliers, except: %i[show destroy], concerns: :activatable
    resources :maintenance_parts, except: %i[show destroy], concerns: :activatable
    resources :maintenance_services, except: %i[show destroy], concerns: :activatable
    resources :maintenance_part_movements, only: %i[index new create]
    resources :vehicle_component_changes, except: %i[show destroy]
    resources :component_change_alerts, only: %i[index show], param: :component_type, constraints: { component_type: /oil|battery|arla_filter/ }
  end

  constraints subdomain: Transjrbi::MAINTENANCE_SUBDOMAIN do
    root 'maintenance_home#index', as: :maintenance_root
  end

  constraints subdomain: [Transjrbi::APP_SUBDOMAIN, Transjrbi::HR_SUBDOMAIN] do
    resources :hr_pendencies, only: :index
    resources :employees, except: :destroy, concerns: :activatable do
      resources :emergency_contacts, only: %i[new create edit update destroy], shallow: true
      resource :dismissal, only: %i[edit update], controller: 'employees/dismissals'
    end
    resources :emergency_contacts, only: :index
    resources :job_positions, except: %i[show destroy], concerns: :activatable
    resources :work_schedules, only: %i[index show]
    resources :work_schedule_days, only: %i[show new create destroy] do
      resources :attachments, controller: 'work_schedule_day_attachments', only: %i[show create destroy]
    end
    resources :vacations, except: :show
    resources :absences, only: :index
    resources :vacation_balances, only: :index
    resources :time_cards, only: %i[index show] do
      post :import, on: :collection
    end
    resources :risk_assessments, except: :show
    resources :disciplinary_actions, except: :show
    resources :life_insurances, only: %i[index new create edit update] do
      resource :exclusion, only: %i[new create], controller: :life_insurance_exclusions
    end
    resources :life_insurance_movements, only: :index
    resources :life_insurance_policies, except: %i[show destroy]
    resources :uninsured_employees, only: :index
  end

  constraints subdomain: Transjrbi::HR_SUBDOMAIN do
    root 'hr_home#index', as: :hr_root
  end

  constraints subdomain: Transjrbi::DOCS_SUBDOMAIN do
    scope module: :docs, as: :docs do
      resources :changelog_entries, only: %i[index show], path: 'novidades'
      get '*path', to: 'pages#show', as: :page, format: false, constraints: { path: %r{[a-z0-9_\-/]+} }
      root 'pages#index'
    end
  end

  constraints subdomain: Transjrbi::APP_SUBDOMAIN do
    get 'integrations', to: redirect('/integrations/atua_account/edit', status: 302)

    namespace :integrations do
      resource :atua_account, only: %i[edit update]
      resource :tomtom_account, only: %i[edit update]
      resource :r2_account, only: %i[edit update]
      resource :open_ai_account, only: %i[edit update]
      resource :evolution_account, only: %i[edit update]
    end

    namespace :copilot do
      get 'connection', to: redirect('/copilot/numbers', status: 302)
      resources :numbers, except: %i[show destroy], concerns: :activatable do
        patch :make_default, on: :member
        resource :connection, only: %i[show create destroy]
        resource :connection_status, only: :show
      end
      resources :contacts, except: %i[show destroy], concerns: :activatable
      resources :faqs, except: %i[show destroy], concerns: :activatable
      resource :metrics, only: :show
    end

    resource :gerensat_docs, only: :show do
      post ':endpoint/execute', action: :execute, as: :execute
    end

    namespace :webhooks do
      resource :evolution, only: :create, controller: :evolution
    end
  end

  constraints subdomain: [Transjrbi::APP_SUBDOMAIN, Transjrbi::LOGISTICS_SUBDOMAIN] do
    resource :company, only: %i[show edit update]
    resources :users, only: %i[index show new create edit update destroy] do
      member do
        patch :activate
        get :confirmation
        patch :confirm
      end
    end
    resources :transport_documents, only: %i[index show] do
      get :customer_options, on: :collection
      get :fiscal_cancellations, on: :collection, to: 'transport_document_fiscal_cancellations#index'
      member do
        post :resync
        patch :disregard_empty_leg
        patch :regard_empty_leg
      end
      resource :distance, only: %i[edit update], controller: 'transport_document_distances'
      resource :fiscal_cancellation, only: %i[new create destroy], controller: 'transport_document_fiscal_cancellations'
    end
    resources :manifests, only: %i[index show] do
      get :customer_options, on: :collection
      get :product_options, on: :collection
      member do
        patch :disregard_empty_leg
        patch :regard_empty_leg
      end
    end
    resources :customers, only: %i[index show] do
      resource :country, only: %i[edit update], controller: 'customer_countries'
      resource :customer_group, only: %i[edit update], controller: 'customer_group_assignments'
    end
    resources :customer_groups, concerns: :activatable do
      patch :regroup, on: :member
    end
    resources :product_groups, concerns: :activatable
    resources :drivers, only: %i[index show edit update destroy]
    resources :expenses, only: %i[index show]
    resources :advance_icms, only: %i[index]
    resources :commission_rules, concerns: :activatable
    resources :freight_split_rules, concerns: :activatable
    resource :freight_split_summary, only: :show do
      resources :months, only: :show, controller: 'freight_split_summary_months', param: :month, constraints: { month: /\d{4}-(0[1-9]|1[0-2])/ }
    end
    resources :export_plants, concerns: :activatable
    resources :export_shortcuts, concerns: :activatable
    resources :macro_regions, concerns: :activatable
    resources :cities, concerns: :activatable
    resources :truck_groups, concerns: :activatable
    resource :own_fleet, only: %i[show edit update]
    resources :empty_legs, only: %i[index show] do
      resource :review, only: %i[new create], controller: 'empty_leg_reviews'
    end
    resources :vehicle_availabilities, only: :index
    resources :vehicle_availability_orders, only: :show, path: 'vehicle_availabilities/maintenance_orders'
    resources :cargo_shipment_forwardings, only: %i[index edit update]
    resources :truck_destinations, only: :index
    resources :fleet_positions, only: :index
    resources :vehicle_stops, only: %i[index new create edit update]
    resources :export_shipments, except: :destroy do
      member do
        patch :cancel
        patch :reopen
      end
    end
    resources :cargo_shipments, except: :destroy do
      collection do
        get :forwarding
        post :forward
        get :origin_city
      end
      member do
        get :cancellation
        patch :cancel
        patch :reopen
      end
    end
    namespace :logistics do
      resources :work_schedules, only: :index
      resources :absences, only: :index
      resources :driver_availabilities, only: :index
    end
    resource :revenue_goals, only: %i[show edit update] do
      post :replicate
    end
    resources :excluded_issuers, only: %i[index new create destroy], concerns: :activatable
    resources :holidays, except: :show, concerns: :activatable
    resources :route_distances, except: :show, concerns: :activatable do
      post :import, on: :collection
    end
    resources :tonnage_rates, concerns: :activatable
    resources :insurance_rates
    get 'insurance_rate', to: redirect('/insurance_rates')
    resources :anticipation_rates
    resource :freight_billing, only: :show do
      get :detail
      get :freights
      get :month
      get :week
      get :product_options
    end
    resource :revenue_projection_history, only: :show do
      get :product_options
      get :freights
      get :calculation
    end
    resource :goals, only: :show
    resources :revenue_projection_day_notes, only: %i[edit update], param: :date, constraints: { date: /\d{4}-\d{2}-\d{2}/ }
    resources :trips, only: :index do
      get :detail, on: :collection
      get :product_options, on: :collection
    end
    resource :export_summary, only: :show do
      get :documents
    end
    resource :fleet_productivity, only: :show do
      get :legs
    end
    resource :third_party_return, only: :show
    resources :freight_expenses, only: %i[index] do
      post :recalculate, on: :collection
    end

    root 'home#index'
  end

  constraints subdomain: ['', 'www'] do
    get '(*path)', to: redirect { |_params, request|
      "#{request.protocol}#{Rails.application.config.x.logistics_host}#{request.port_string}#{request.fullpath}"
    }
  end
end
