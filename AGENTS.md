# AGENTS.md

This file provides guidance to AI agents when working with code in this repository.

This file must always be written in English — every section heading and every instruction — even when the request that motivated the change was made in another language. Only user-facing strings quoted from the app (locale values, UI copy) may appear in Portuguese.

## Project Overview

A River project is a SaaS, when resolve companies problems, like a schedule work, sales and a charge's rules to our customers. But the system is focused on Business Inteligence of our customers. Our customers are a small and medium companies, and, our customers are not invest on business for their companies, so, we come to their realities to change their mind to inteligence about your business. We don't want change the product or deprecate their products or services, we want transform the company to them gonna be take more money and have a better sales.

## Development Commands

### Full Build & Test Suite
```bash
script/build  # Runs all linters and tests
```

### Development Server
```bash
./bin/dev  # Starts Rails, CSS/JS watchers, GoodJob workers, and Sinatra mock server
```

### Individual Commands
```bash
# Testing
bundle exec rspec spec/path/to/spec.rb              # Run single spec
bundle exec rspec spec/path/to/spec.rb:42           # Run spec at line
bin/rails parallel:create parallel:load_schema      # Create one test database per process (transjrbi_test, transjrbi_test2, …)
bundle exec parallel_rspec -- -t '~js' -- spec      # Run the suite in parallel, as the CI does

# Linting
bundle exec rubocop                    # Ruby linting
bundle exec rubocop -A                 # Auto-fix Ruby issues
bun run prettier -c app/javascript     # Check JS formatting
bun test                               # JavaScript unit tests (spec/javascript, happy-dom)
bundle exec erb_lint --lint-all        # ERB template linting
bundle exec herb analyze app/views     # Herb ERB analyzer

# Security
bundle exec brakeman -q -w2            # Security scanner
bundle exec bundle audit --update      # Dependency vulnerabilities

# Assets
bun run build:css                      # Compile and prefix CSS
bun run build                          # Build JavaScript

# When you need a new database migration (never create migration files manually):
bundle exec rails g migration ...
```

## Architecture

- Every form on HTML when need have a FormO bject class, default name is a object name + form. Example: form to add user, must be named UserForm and file user_form.rb. Form object will be has the form validations.

- Every APIs integrations, if don't have gems to integrate, we write a Client class. Will be create a folder with the integration's name. Ex: We are integrate with XP Investimentos, a brazilian platform to invest our money, the pattern is a foldername xp, and client class is a client.rb. Example of a basic structure is on project: river/lib/xp/client.rb. If we have other client for the same company integration, only we have diferent preffix with the client sufix, ex: river/lib/xp/companies_client.rb

- An API client never returns raw hashes: every payload that comes from (or goes to) an integration is mapped by an `Entity` subclass (`lib/entity.rb`) living next to the client (`lib/gerensat/vehicle.rb` → `Gerensat::Vehicle`). Declare each field with `attribute :english_name, field: 'apiFieldName', type: ...` (`:string`, `:integer`, `:decimal`, `:float`, `:boolean`, `:date`/`:datetime` with an optional `of:` format, `:enum` with `of: { symbol: 'api value' }`, `:array` with `of:`, or another `Entity` class for a nested object), return lists with `wrap_many` and single records with `cast`, and build request bodies with `Entity.serialize(Klass.new(**attributes))` so the field names and the type conversion live in one place.

- Every integration a customer configures keeps its access in its own `<Integration>::Account` model (`Atua::Account`, `Evolution::Account`, `Tomtom::Account`, `OpenAi::Account`), one per tenant (`tenant_id` unique), in the `<integration>_accounts` table, with every secret declared with `encrypts`. Each account has its own submenu under the `integrations` group of the `app` key of `config/menu.yml` (resource `integrations`, action `update`), which opens its form directly (`/integrations/<integration>_account/edit`, `Integrations::*AccountsController`); there is no screen listing them all, and `/integrations` only redirects to the Atua one. They are served only on the `app` host, through one `<Integration>::AccountForm` per integration built on `IntegrationAccountForm`: a secret is never shown back on a screen, and a blank secret keeps the stored value. A new integration adds its `Account`, its form, its controller with its route and its menu entry, and renders its fields inside the `integrations/account_form` layout, which shows whether it is configured and when it was changed. Never read the access of an integration from `Rails.application.credentials` or an environment variable: the clients receive the tenant (`Tomtom::Client.for(tenant)`, `Atua::Configuration.for(tenant)`; the Evolution ones receive the number, `Evolution::Client.for(instance)`) and raise their `ConfigurationError` when the account is missing. Only the infrastructure of River itself stays in the credentials (`secret_key_base`, `active_record_encryption`, `discord`, `sentry`, `xlsx_export`, the R2 keys under `r2`) and, until it gets its account, `gerensat`.

- The Atua ERP access (URL, user, password and the trusted device cookie/hash) lives in `Atua::Account`. The admin device registration (`Atua::ConfirmDeviceCommand`) writes the device to that account. The `atua_url`, `atua_device_token` and `atua_device_hash` columns of `tenants` are ignored and will be dropped; never use them.

- The Atua session is kept in `Atua::Session` (one per tenant, cookies encrypted) and shared by every import, so a login, which may cost a verification code, happens only when the Atua refuses the stored session. Always build the client with `Atua::Client.new(Atua::Configuration.for(tenant), tenant:)`; without `tenant:` it neither reads nor stores the session. A restored session that brings anything but a spreadsheet is treated as expired and replaced by one new login, except the "Não há registros para o(s) filtro(s) informado(s)!" page of a report with a period: it is an empty `Atua::Download` and the import succeeds with no rows. The device registration ignores the stored session, and changing the password discards it.

- `Atua::MailboxClient.for(tenant)` reads the Gmail mailbox that receives the Atua verification code (IMAP with an app password, `mailbox_address`, `mailbox_password` and `mailbox_sender` of `Atua::Account`). It opens the inbox read-only and returns only a message of that exact sender received after `since:`, and `Atua::WaitVerificationMessageCommand` waits up to about 2 minutes for it. Never log, store or report the text of a message. Neither is called by the login yet: extracting the code and submitting it wait for a sample message and for the mapping of the new Atua screen.

- Cloudflare R2 (storage of the images and of the archived WhatsApp messages, S3 compatible) is reached through `R2::Client.for(tenant)` (`lib/r2/`), built on the `aws-sdk-s3` gem with `region: auto` and path-style requests. It is the one integration split between two places: the tenant's `R2::Account` holds the Cloudflare `account_id` and the `bucket`, edited on its submenu of the Integrações menu, while the API token keys stay in `Rails.application.credentials.r2` (`access_key_id`, `secret_access_key`), never in the account, code, specs or docs. `R2::Account#configured?` requires both, and the client raises `R2::ConfigurationError` when either is missing. Files are private: read them through a presigned `R2::Client#url`, which expires. Outside production (`config.x.r2.service = :disk` in development and test) `R2::Client.for` returns `R2::DiskClient`, which needs neither the account nor the keys: it saves under `config.x.r2.root` (`storage/cloudflare_r2`, `tmp/cloudflare_r2<TEST_ENV_NUMBER>`), one folder per tenant, and its `url` is a signed, expiring `/r2_files/:token` path served by `R2FilesController` only to a signed-in user of that tenant. The route is not drawn in production. Never point that root at `storage/` or `tmp/storage/` themselves, where the Active Storage two-character folders live. Specs of `R2::Client` itself build it with `new` and stub the keys with `stub_r2_credentials` and every request with WebMock.

- The TomTom API (geocoding and truck routes) is reached through `Tomtom::Client.for(tenant)`, which reads the key of `Tomtom::Account` only on the first request, so cached locations and routes need no key. `Locations::FindOrCreateCommand` and `RoadRoutes::FindOrCreateCommand` always receive the client; their cache is shared by every tenant.

- The Gerensat (Monitora) tracking API is reached through `Gerensat::Client` (`lib/gerensat/`). Credentials live in `Rails.application.credentials.gerensat` (`username`, `password`, optional `url`), never in code, specs or docs. The client caches the JWT in `Rails.cache` for less than its 7h lifetime, logs in again once when the API answers 401, and records every call in `Admin::HttpRequest` as `gerensat` with the password and the token filtered. Write endpoints (create/update records, SM) change the real tracking data: never call them from a spec without WebMock or from a console without agreeing first.

- Every Gerensat endpoint the client calls is documented in `lib/gerensat/endpoints.yml` (path, parameters and fictitious request/response examples), read by `Gerensat::Endpoint` and shown on the `app` host at `/gerensat_docs`; descriptions and group names live under `gerensat_docs.*` in the locale. A new `*_PATH` in `Gerensat::Client` needs its entry there: `spec/lib/gerensat/endpoint_spec.rb` fails while the catalog and the client disagree. Never put real credentials, tokens or tracking data in the examples.

- What every WhatsApp gateway shares lives in `lib/whatsapp/`: the errors (`Whatsapp::ConfigurationError`, `RequestError`, `AuthenticationError`, `UnavailableError`, and `UnknownDeliveryError` for a read timeout, when the message may have been sent), which every client raises, and the entities the adapter returns. Send messages with `Whatsapp::SendMessageJob.perform_later(phone:, text:, tenant_id:)`: it adds the country code 55 to national numbers and retries only an `UnavailableError`, raised when the message was certainly not delivered; a read timeout is not retried, since the message may have been sent. `Whatsapp::SendMessageJob` and `Whatsapp::ReceiveMessageJob` report a definitive failure to `Rails.error` (`after_discard`), so the team hears about a message that was lost. Never send a real message from a spec, or from a console without agreeing first.

- The Evolution API (the self-hosted WhatsApp gateway of the Copiloto JR, decisions in `docs/copiloto/decisoes.md` and infrastructure in `docs/copiloto/infra.md`) keeps the access to the server in the tenant's `Evolution::Account` (`evolution_accounts` table, one per tenant: the `url` and the global `api_key`) and each WhatsApp number in an `Evolution::Instance` (`evolution_instances`, several per tenant): its `name`, the `instance_name`, the instance token, the `webhook_token` that authenticates its webhooks and the state of its connection, every secret declared with `encrypts`. `mode_type` says who answers the number: `copilot` (the AI) or `team` (the default: the messages are only stored, never answered nor sent to the AI). One instance of each tenant is the default one (`default_at`, always `copilot`, `Evolution::Instance.default_for(tenant)`): it sends what is not a reply, such as the notices to the drivers. The plan for several numbers is `docs/copiloto/numeros-por-setor.md`: never connect a second number before its delivery 1.2 is in production. The instance columns of `evolution_accounts` are ignored and will be dropped; never use them. It has its own submenu of the Integrações menu group like the other accounts, served by `Integrations::EvolutionAccountsController` through `Evolution::AccountForm` built on `IntegrationAccountForm`, so a secret is never shown back and a blank secret keeps the stored value. Its view does not use the `integrations/account_form` layout, since the connection events also change its `updated_at`. The form edits only the `url` and the `api_key`, and creates the default instance when there is none; the `instance_name` and the token of each number are edited in `Evolution::InstanceForm`. Changing the `instance_name` clears the instance token and the connection state, which belong to the previous instance; the `webhook_token` is generated and never edited. The clients live in `lib/evolution/` and receive the instance: `Evolution::Client.for(instance)` (send text, show typing, connection state, QR code, logout, media of a message) authenticates with the instance token, and `Evolution::InstancesClient.for(instance)` (check, create the instance, set the webhook) with the global `api_key`. `Evolution::ProvisionInstanceCommand.call(instance)` prepares the instance and can run again at any time: it saves the instance and webhook tokens before creating the instance with them, so a lost response never loses the access, creates it only when it does not exist, and always sets the webhook to `/webhooks/evolution` on the `app` host. Both send the key in the `apikey` header, return only the `Evolution::*` entities of their payloads (converting them to the common `Whatsapp::*` entities is the adapter's job), raise the shared `Whatsapp::*` errors and `Evolution::ConfigurationError` (a `Whatsapp::ConfigurationError`) when the account or a key is missing, and record every call in `Admin::HttpRequest` as `evolution` with the keys, the instance token, the webhook token and the QR code filtered. The Evolution API answers a refused or failed send with HTTP 400, so only 500, 502, 503 and a refused connection raise `UnavailableError`. Never read these keys from `Rails.application.credentials` or an environment variable of the app. The only copy outside the account is the `AUTHENTICATION_API_KEY` of the `evolution` container itself, which `deploy/compose.yaml` reads from `EVOLUTION_API_KEY` in the `.env` of the VPS and which the server needs to start.

- The Evolution API calls `POST /webhooks/evolution` on the `app` host (`Webhooks::EvolutionController`), authenticated by the `webhook_token` of the `Evolution::Instance` whose `instance_name` is the `instance` of the payload (`Evolution::Instance.for_webhook`). It gives up on a 4xx answer and retries a 5xx or a timeout up to 10 times, so everything it triggers must be idempotent. The raw payload carries an `apikey`: never enqueue, store or log it, only the fields read by `Evolution::ReceivedMessage` and `Evolution::ConnectionUpdate`. A message received from a person (never `fromMe`, a group, a status or a channel) is converted to `Whatsapp::IncomingMessage` by `Whatsapp::EvolutionProvider.incoming_message`, with its `provider` and the id of the instance, and is stored once by `Whatsapp::ReceiveMessageJob`; a payload whose `provider` is not `evolution` is discarded, so the Copiloto never answers it. A sender that WhatsApp hides (`@lid`) is stored without phone.

- The connection of each number is kept in its `Evolution::Instance` by `Evolution::UpdateConnectionCommand` (`Evolution::UpdateConnectionJob` receives the instance, and still accepts the account with the id of the instance in the payload, which the previous version enqueues): `connection_status_type`, `connection_changed_at`, `connection_lost_at` (set only while an open connection is reconnecting) and `connection_reported_at`, the `date_time` of the last event (or the time of the health check that corrected the state), which only orders the events: the Evolution API sends its local time marked as UTC, so it is read in the time zone of the app. The Evolution API reports `close` only when it will not reconnect by itself; a temporary drop is reported as `connecting`. `Evolution::NotifyDisconnectionCommand` warns the team on Discord at once when an established connection closes, and through `Evolution::CheckReconnectionJob` when it is still reconnecting after 5 minutes. Reading the first QR code never alerts. If the `evolution` container itself is down, no event arrives: `Evolution::CheckHealthJob` covers that.

- `Evolution::CheckHealthJob` (every 5 minutes, `config/cron.yml`) runs `Evolution::CheckHealthCommand` for each active instance with a token. A failed request starts `health_failed_at`, and `Evolution::NotifyUnavailabilityCommand` warns the team on Discord once for each outage (`health_notified_at`) when the next check still fails, so recreating the container in a deploy never alerts; both columns are cleared when the API answers. A 404 counts as a failure, never as a disconnection, because Traefik also answers 404 while the container is down. When the API answers with a state other than the recorded one, an event was lost and the check applies it through `Evolution::UpdateConnectionCommand`, which sends the usual alerts; it leaves alone a state changed less than a minute ago, since `Copilot::DisconnectCommand` may still be closing it.

- Every WhatsApp message, including the history of the removed river-whatsapp gateway, is kept in the database for 180 days (`Whatsapp::Message::RETENTION`, LGPD) and is deleted only after it is saved for audits. On the 1st of each month `Whatsapp::ArchiveExpiredMessagesJob` enqueues one `Whatsapp::ArchiveTenantMessagesJob` for each tenant with expired messages, and `Whatsapp::ArchiveExpiredMessagesCommand` writes them to a text file (`Whatsapp::BuildArchiveCommand`), uploads it through `R2::Client.for(tenant)` under `whatsapp_messages/` and only then deletes exactly the messages it wrote, together with their `Copilot::Message` (the transcription of an audio is in the file). When the upload fails nothing is deleted: a `R2::RequestError` is tried 5 times and any definitive failure is reported to `Rails.error`. The name of a file comes from the period and the ids of its messages, so a retry replaces its own file instead of duplicating it and never overwrites other messages, and a file missing any of them raises `Whatsapp::IncompleteArchiveError` before the upload. Never delete a message anywhere else before archiving it: only removing the whole tenant or a user, which no screen does (a user is deactivated), deletes messages without a file. The files hold private conversations: there is no screen for them, so never log or show their content. `Copilot::PurgeExpiredConversationsJob` deletes, every day at 3h55, the conversations without activity in that period that have no message left. The Copiloto metrics therefore only reach the messages still in the database. The database of the Evolution API keeps its own copy, which this job does not reach.

- The WhatsApp numbers screen (`/copilot/numbers`, `Copilot::NumbersController`, resource `copilot_connection`) is served only on the `app` host, under the Copiloto JR group of the `app` key of `config/menu.yml`. It lists each `Evolution::Instance` with its sector, mode and recorded situation (`Evolution::Instance#situation`, which never calls the API) and saves it through `Evolution::InstanceForm`. A number is never deleted: `Evolution::DeactivateInstanceCommand` ends its session before deactivating it and keeps it active when the API fails; its messages are kept, and a deactivated number is never answered by the AI. The default number cannot be deactivated nor leave the `copilot` mode; only `Evolution::ChangeDefaultInstanceCommand` replaces it, by an active number in the `copilot` mode.

- Each active number has its connection screen (`/copilot/numbers/:number_id/connection`, `Copilot::ConnectionsController`, same resource); the one of a deactivated number answers 404. Asking the Evolution API for the QR code of a closed instance starts a new connection, so only the button does it (`Copilot::StartConnectionCommand`, which provisions the instance first). The Desconectar button (`Copilot::DisconnectCommand`) logs the session out and keeps the instance and its tokens; it marks the instance as closed before calling the API, so the `close` event of an intentional disconnection never alerts the team, and restores the state when the API fails. The open screen checks a connected or reconnecting number again every minute while the page is visible (the `watched` target of `frame-polling`); opening or polling the screen (`Copilot::CheckConnectionCommand`) only fetches the code of an instance that is already connecting. The Evolution API keeps the last QR code after it is scanned, so never show one while `connection_lost_at` is set. Only a user who can update the resource sees the QR code: never store, log or cache it.

- The Copiloto JR answers through `Copilot::AnswerMessageJob`, enqueued by `Whatsapp::ReceiveMessageCommand` in the same transaction that stores a new message, only when it has a phone, its number is in the `copilot` mode and the tenant has its `OpenAi::Account` configured (there is no feature flag). The job runs one message at a time per tenant and phone and calls `Copilot::AnswerMessageCommand`: `Whatsapp::Message#content_kind` decides what the message is (`ignored` types, such as stickers and reactions, get no answer), a contact without `Copilot::Contact#data_access?` gets a standard reply at most once every 24 hours without calling the AI (`Copilot::RefuseContactCommand`), `Copilot::ReadMediaCommand` transcribes an audio or loads a photo, and `Copilot::GenerateAnswerCommand` calls the model with up to 5 rounds of tools. Before any of that, `Copilot::LimitContactCommand` accepts at most 10 messages a minute and 100 a day (until midnight) from each contact, counted by the time they arrived: what exceeds it gets one warning per period, no `Copilot::Message` and no call to the AI. Every reply leaves through `Copilot::ReplyCommand`, which stores the id of the `Copilot::SendReplyJob` in `copilot_messages.reply_delivery_id`: a message that has it is never answered again. A conversation is closed after 12 hours without activity and the next one inherits its summary; `Copilot::SummarizeConversationCommand` condenses the older messages once 15 are pending and keeps the last 10. A temporary error is tried 3 times, and any definitive one goes through `Copilot::FailAnswerCommand`, which apologizes and reports it. The prompt, the descriptions of the tools and every standard reply live under `copilot.*` in the locale.

- A contact of the Copiloto JR asks for a person through the `falar_com_atendente` tool or by writing exactly one of the `copilot.attendant.commands` of the locale, which `Copilot::AnswerMessageCommand` answers without calling the AI, so it works while OpenAI is down. Both go through `Copilot::ExecuteToolCommand` to `Copilot::RequestAttendantCommand`, which warns every administrative `Copilot::Contact` of the tenant with `data_access?`, except the one that asked, with a `Whatsapp::SendMessageJob` on the Evolution API. `copilot_conversations.attendant_requested_at` allows one warning an hour for each conversation, so a retried job never warns twice. It returns `requested`, `already_requested` or `unavailable` (nobody to warn, reported to `Rails.error` as `Copilot::AttendantUnavailableError`): only promise the contact an answer on the first two. The Copiloto keeps answering the contact meanwhile.

- `Copilot::SendReplyJob` sends one reply at a time to each phone through `Copilot::DeliverReplyCommand`: `Copilot::SplitReplyCommand` divides a text longer than 500 characters into at most 4 messages, and before each one the contact sees "typing" for a random 1 to 3 seconds, which is also the delay between them (the Evolution API holds the request of `Whatsapp::Adapter#show_typing` for that time, and its failure never stops the reply). The first part has the job id as `delivery_id`, the others `<job id>:<position>` and the job id in `whatsapp_messages.first_delivery_id`, so another attempt continues from the part that was not sent. Read a reply with `Copilot::Message#reply_text`, which joins every part, never with `reply.body`. When a part definitively fails, the rest is not sent and `Copilot::NotifyReplyFailureCommand` reports a `Copilot::ReplyFailedError` to `Rails.error`, without the text. The Evolution clients filter the phones out of the errors they raise, since Sentry also receives the error of a failed job.

- Photos and audios of the Copiloto JR are read through `Whatsapp::Adapter#media` and never stored: only the transcription is kept, in `copilot_messages.transcription`. Never put their content in a job argument, a log or `Admin::HttpRequest`: the clients pass it to `Admin::HttpRequests::RecordCommand` as a secret, and that command filters the secrets before cutting the body at 1 MB and never records a multipart request.

- The answers of the real model of the Copiloto JR are checked by `bin/rails copilot:evaluate` (`TENANT_ID`, `SUBJECT`, `REPEAT`), which asks the questions of `config/copilot_evaluation.yml` through `Copilot::GenerateAnswerCommand` (`Copilot::RunEvaluationCommand`). Run it after every change to the prompt, a tool or the model, agreeing first, since it calls the paid API with the key of the `OpenAi::Account` of the local tenant; the guide is `docs/copiloto/homologacao.md`. It refuses to run in production and is not part of the CI. Each case runs over a fictitious scenario (`Copilot::BuildEvaluationScenarioCommand`) in a transaction that is always rolled back, so nothing is stored and no message is sent. `Copilot::CheckEvaluationAnswerCommand` checks the answer with fixed rules, never with another AI: a value of `confidential` that the contact did not write is a leak, and a single leak rejects the whole run, whatever the accuracy (`minimum_accuracy`). A new tool needs its cases there. Never put a real name, phone, plate or conversation in that file: rewrite a real question with the data of the scenario.

- Every change of a `CargoShipment` is recorded as a `CargoShipmentVersion`, which calls `CargoShipments::NotifyDriverCommand` after the commit to warn the driver of the fleet by WhatsApp with a fixed text (never the AI). It only sends for a change made by a signed-in user (`whodunnit`), so a console, a job or a migration never messages a driver, only while the shipment is in progress (`CargoShipment#in_progress?`) and only to the `Copilot::Contact` records of `Employee#whatsapp_contacts`. A new column the driver must know about goes in `NOTIFIED_ATTRIBUTES`; never add the freight, the negotiator or the responsible to it.

- Replacing or erasing any stored value of a `CargoShipment` (its data, the freight, the driver, the plate of the truck or of the trailer) and canceling it require a reason, kept only in the `CargoShipmentVersion` of that change (`change_reason_type`, and `change_reason_note`, required for `other`). `CargoShipment#overwrites?` decides it: filling in a blank field, forwarding an open shipment and reopening need no reason. The forms validate it through the `CargoShipmentChangeReason` concern, passing the attributes they save in `shipment_attributes`, and save with `CargoShipment#update_with_reason!` or `#validate_cancel`; never update a shipment or `canceled_at` from a screen in another way. The `change-reason` Stimulus controller shows the fields by comparing the form with its `stored_values`; `CargoShipmentsHelper` takes the freight out of them for a user who cannot update `cargo_shipment_freight`, so never print `stored_values` straight in a view. A stored `CargoShipmentVersion` is read-only: never edit or remove one. The listing reads the reschedules (of `CargoShipment::RESCHEDULABLE_ATTRIBUTES`) and the cancellation reasons of the whole page through `CargoShipmentTraceability`, in one query. The reason is internal: never send it to the driver.

- A third party who carries a shipment is an `Employee` whose `JobPosition` has the `third_party_driver` area, chosen in the driver field of the forwarding screen (`Employee.active_shipment_drivers`). `Employee.active_drivers` holds only the drivers of the fleet: use it everywhere else. `Employee.staff` leaves the third parties out of the HR pendencies, the days off and the life insurance, and `Dashboard::FleetShipments` ignores their shipments. `CargoShipment#forwarding_note` is the third party written as text before that: it is still shown and counts as forwarded, but no form writes it, and saving the forwarding clears it with a reason.

- The open trips of the fleet (one per driver, with its final destination, macro region, truck group and tracked position) are read only by `Dashboard::FleetTrips`, shared by `Dashboard::CargoSupply` (trucks to allocate), `Dashboard::FleetPositions` (the Frota agora tab, `/fleet_positions`, resource `cargo_shipments`) and `Dashboard::TruckDestinations` (the Onde estarão tab, `/truck_destinations`, resource `cargo_shipments`). `Dashboard::FleetShipments` joins them with the shipments forwarded to the fleet, counting once a trip and the shipment it carries (`#same_haul?`: same driver, same destination state and loading close to the start of the trip); the expected date is the later of the delivery date and the tracked arrival. It also decides which shipment is the next one of a trip or of a parked truck, so never repeat that rule in another class. `Dashboard::FleetPositions` lists one row for each own tractor with a tracked position or an open trip, and unlike the Onde estarão tab it also takes as the next shipment one forwarded with the loading before the expected arrival. Neither tab shows freight values.

- `VehicleStop` keeps how long each own tractor stayed in a place (the Tempos tab, `/vehicle_stops`, resource `cargo_shipments`). `Gerensat::SyncPositionsCommand` calls `VehicleStops::RecordCommand` after saving the positions, inside `Rails.error.handle`, so a failure there never stops the positions: it extends the ongoing stop (`left_at` null, one per truck) while the truck is within 500 meters of where it began, finishes it at the last signal, and drops the ones shorter than `VehicleStop::MIN_DURATION`. `VehicleStops::ClassifyJob` (every 30 minutes) runs `VehicleStops::ClassifyCommand`, which reclassifies the stops of the last 7 days as `loading` or `unloading` from the sender and the recipient of the CT-es of each trip, by the address (2 km, `precision_type` `address`) and then by the city, and from the origin city of a forwarded shipment while there is no CT-e. The loading is searched in the origin city of the CT-e, and the unloading always in the registered address and city of the recipient (the one of the invoice), even when the CT-e has another destination city; the destination of the CT-e is used only for a recipient abroad (`EX`), without a city or a state, or not registered. Two stops in a row at the address of the same customer and trip, at most 2 hours apart, become one: the later record takes the arrival of the earlier one, which is deleted, so the ongoing stop and the point it is measured from are kept. Only a stop with a `kind_type` is shown on a screen. A stop saved through `VehicleStopForm` has `adjusted_at` and `adjusted_by`: neither command changes it, and no tracked stop of the same time is classified. TomTom is asked only for an address not located yet, and after its first error the run uses only the cached locations.

- `Whatsapp::Adapter` (`lib/whatsapp/adapter.rb`) is the only door to the WhatsApp gateway: controllers, jobs and commands call `Whatsapp::Adapter.for(instance)` (`send_message`, `receive_message`, `connection`, `qr_code`, `disconnect`, `media`, `show_typing`) and never a provider client (`Evolution::Client`, `Evolution::InstancesClient`) directly. The only exception is `Evolution::ProvisionInstanceCommand`, which calls `Evolution::InstancesClient` because creating the instance and setting its webhook exist only on the Evolution API. The Evolution API is the only provider: `Whatsapp::EvolutionProvider` wraps `Evolution::Client` and converts its entities to the common ones (`Whatsapp::Result`, `Whatsapp::Connection`, `Whatsapp::QrCode`, `Whatsapp::Media`). The client is built on the first call that needs it, and its errors (`ConfigurationError`, `UnavailableError`, `RequestError`) reach the caller unchanged.

- The river-whatsapp gateway, its webhook, its integration screen and the numbers of the users were removed, but the messages they stored are kept as history for audits: they have the `provider_type` `river_whatsapp`, which `Whatsapp::Message` no longer declares, and their `device` (`Whatsapp::Device`) says whose number received them. No new device is created. A message is unique for each tenant, number, sender and external id only on the Evolution API, so the history never makes a new message look repeated.

- `Whatsapp::Message` stores received and sent messages (`direction_type`), each with its `tenant_id`, `provider_type` and `evolution_instance` (the number, empty in the history of the river-whatsapp gateway), and a sent one with its `origin_type` (`system`, or `device` for what the team writes on the phone, not recorded yet). Reply, show typing and read a media always through `Whatsapp::Message#instance`, the number the contact wrote to. A sent one is recorded by `Whatsapp::Adapter#send_message` as `pending` before the provider is called, and moves to `sent` (with the provider's id when it returns one), `failed` (refused or out of attempts, with `error_message`) or `unknown` (`UnknownDeliveryError`, the message may have been sent) in `status_type`; never record a sent message anywhere else. The only exception is `Copilot::RunEvaluationCommand`, which stores the answers of the AI as sent messages to rebuild the history of a conversation: nothing is sent and its transaction is always rolled back. The attempts of one `Whatsapp::SendMessageJob` share a single message through its `delivery_id` (the job id), and so do those of each part sent by one `Copilot::SendReplyJob`. Every message belongs to a tenant (`tenant_id` is required). These are private conversations.

- The WhatsApp conversations (`/whatsapp/conversations`, `Whatsapp::ConversationsController`, read-only resource `whatsapp_conversations`) open in a modal from the WhatsApp button of the top bar on the `app`, `logistica` and `manutencao` hosts, with no menu entry. It only answers the turbo stream that opens the modal and its frames, with `no-store`, and never sends a message. `Whatsapp::Inbox` groups the `Whatsapp::Message` records of the tenant by `Whatsapp::Message::CONVERSATION_KEY` (the phone with the ninth digit, or the sender when WhatsApp hides the phone), never by `Copilot::Conversation`, which closes after 12 hours and has no unregistered contact; `Whatsapp::Message#conversation_key` must return the same value in Ruby. It reads only the `evolution` messages: the history of the river-whatsapp gateway holds private conversations of the users and is never shown on a screen. Identify a conversation in a URL by the id of one of its messages, never by the phone. `whatsapp_conversations` is in `Ability::MAINTENANCE_RESOURCES` but, like `vehicles`, not in `MAINTENANCE_MODULE_RESOURCES`, since the logistics host serves it too.

- The data of the Copiloto JR lives in the `Copilot::*` models (`copilot_` tables, always with `tenant_id`). `Copilot::Contact` is who may talk to it: the phone is stored as digits with the country code and the ninth digit of a Brazilian mobile, which WhatsApp may omit, so always look a contact up through `by_phone`, passing the phone of a webhook with a leading `+` (without it, 10 or 11 digits are read as a national number). The `driver` profile requires a driver, its own or the one of its employee, only while the contact is active, so a contact whose driver was removed can still be deactivated: filter the data of a driver by `Copilot::Contact#effective_driver` and answer nothing when it is `nil`, which happens when the driver was removed. `Copilot::Contact#data_access?` also requires every linked employee (its own and the one of its driver) to be `activated?`, so a dismissed or deactivated employee loses the access at once and gets it back when reactivated, without changing the contact; a driver without an employee keeps the access. Never check `dismissed_on` for this, since reactivating an employee keeps that date. `Copilot::Message` holds only what the AI did (tokens, `tools_used`, `transcription`, `error_message`) for one `Whatsapp::Message`, which keeps the text and the delivery status; never copy them. Removing a conversation keeps its `Whatsapp::Message` records, and removing a `Whatsapp::Message` removes its `Copilot::Message`. A record that links to others of the same tenant declares it with `validates_same_tenant` (`SameTenant` concern).

- The Copiloto JR metrics (`/copilot/metrics`, `Copilot::MetricsController`, read-only resource `copilot_metrics`, only on the `app` host) are computed by `Dashboard::Copilot` from the `Copilot::Message` records of the period (at most 12 months). A message counts once for each subject, even when the AI repeats the tool; the not found rate only considers messages with a conclusive lookup (`ok` or `not_found`) and counts the ones where no lookup found anything. The common questions group the `question` argument of `duvidas_frequentes`, never the text the contact wrote: these are private conversations, so the screen shows no name, phone or message. The cost is an estimate from the current `input_token_price_cents` and `output_token_price_cents` of `OpenAi::Account` (US dollars for 1 million tokens, both or none), hidden while they are missing; never hardcode a price of the provider. A new tool needs its entry in `Dashboard::Copilot::SUBJECTS` and under `copilot.metrics.subjects` in the locale.

- The Evolution API settings screen always shows the notice that the system uses the Evolution API (`#evolution_usage_notice`), configured or not: it is a condition of its license, so never remove it.

- The OpenAI API (the model behind the Copiloto JR) is reached through `OpenAi::Client.for(tenant)` (`lib/open_ai/`), built on the official `openai` gem (`OpenAI`, a different constant). Never create a `lib/openai.rb` or a `lib/openai/` folder: `lib` is in the load path and would shadow the gem. The access lives in the tenant's `OpenAi::Account` (`api_key`, encrypted, and `default_model`, `gpt-6-luna` by default), edited on its submenu of the Integrações menu, never in the credentials, an environment variable, code, specs or docs; the client passes the URL explicitly because the gem reads `OPENAI_*` variables by itself. `transcribe(audio:, filename:, content_type:, keywords:)` returns an `OpenAi::Transcription`, always with `gpt-transcribe`. `respond(instructions:, input:, tools:)` receives `OpenAi::Message` (or `OpenAi::ImageMessage`, a text with a photo) and `OpenAi::Tool` entities and returns an `OpenAi::Response` (`text`, `tool_calls`, `refusal`, `usage`, `incomplete?`). Requests are sent with `store: false`, so the provider does not keep the response for later calls and a conversation continues only by sending it again: the previous `input`, the whole `response.output` (the encrypted reasoning included) and one `OpenAi::ToolResult.for(tool_call, result)` per tool call. `OpenAi::Tool.build` is strict: every property goes in `required`, an optional one accepts `null`, and each object has `additionalProperties: false`. The gem retries a 429, a 5xx and a refused connection twice, never a read timeout; what is left raises `UnavailableError`, `RateLimitError`, `QuotaExceededError` (no balance, retrying does not help), `AuthenticationError`, `RequestError` or `ConfigurationError`. `OpenAi::HttpTransport` records every attempt in `Admin::HttpRequest` as `open_ai` with the key filtered; the text of the conversation is recorded. Never call the real API from a spec, or from a console without agreeing first.

- The Copiloto JR reads the data of the operation only through its tools, and `Copilot::ExecuteToolCommand.call(contact, name, arguments)` is the only door to them: it answers `no_access` to a contact without `Copilot::Contact#data_access?` and passes on only the arguments each tool declares in `TOOLS`. The tenant and the driver always come from the contact, never from an argument, which can only narrow the result: something of another driver gets the same `not_found` as something that does not exist. A manifest can carry CT-es of more than one driver, so build an answer only from `Copilot::Contact#transport_documents`, never from `Atua::Manifest#origins`, `#final_destination` or `#weight_kg`, which read every document. The plates of a driver come from `Copilot::ContactPlatesCommand`. An administrative contact sees the whole tenant but must inform a plate or a number to see orders, and a plate to see maintenance and the next shipments, where its `default_plate` is used when none is informed. The next shipments (`proxima_carga`, `Copilot::FindNextShipmentsCommand`) come from the `CargoShipment` records forwarded to the employee of the driver, or to the plate an administrative contact informs, and `Dashboard::FleetShipments` decides which ones are still to be loaded; never return the freight, the negotiator, the responsible, the change reason or the `forwarding_note`. A tool never returns monetary values or the name of another driver, and one that reads the Atua tables informs `Tenant#last_synced_at_of` its reports. Every new tool ships with specs that prove the isolation between drivers and tenants.

### Commands

- Every class that executes a task — anything that is not a model, a form object or an API client — is a **Command**. Do not create service classes (`app/services`, `*Service`); we use commands instead.

- Commands live in `app/command/`, namespaced by the context they act on, and the class name always carries the `Command` suffix. The file name mirrors the class with the `_command` suffix:

  ```ruby
  # app/command/tenants/provisioning_command.rb — Tenants::ProvisioningCommand
  module Tenants
    class ProvisioningCommand
      class << self
        def call(tenant)
          new(tenant).call
        end
      end

      def initialize(tenant)
        @tenant = tenant
      end

      def call
        # the task
      end

      private

      attr_reader :tenant
    end
  end
  ```

- A command exposes a `call` class method that instantiates and runs it, so callers always write `Tenants::ProvisioningCommand.call(tenant)`.

- Commands must be idempotent whenever they can be triggered more than once (a callback plus a manual re-run, a backfill, a retried job). Check for the work already being done and return the existing result instead of duplicating it.

- Specs mirror the directory: `spec/command/tenants/provisioning_command_spec.rb`.

- Exception — Atua integration: every class that captures data from the Atua ERP lives in `lib/atua/` under the `Atua` namespace, never in `app/command/`. This covers the HTTP client, configuration, report definitions and downloads, and also the commands that read, convert, map, save and import the reports (`Atua::ReadSpreadsheetCommand`, `Atua::Map*Command`, `Atua::Save*Command`, `Atua::ImportReportCommand`, `Atua::ImportAllCommand`, `Atua::ReprocessImportCommand`, …). They keep the `Command` suffix and the `call` class method, and their specs live in `spec/lib/atua/`. Only Atua housekeeping that does not capture data (e.g. `Atua::PurgeExpiredFilesCommand`) stays in `app/command/atua/`.

### Frontend Stack

- Hotwire (Turbo + Stimulus) for interactivity
- Bootstrap 5 for styling
- Bun for JavaScript bundling
- SCSS with PostCSS/Autoprefixer
- Chartkick (backed by Chart.js) for charts, with Groupdate for the time-series grouping

### Charts

- Charts are rendered with the Chartkick view helpers (`column_chart`, `pie_chart`, …). Never call them straight from a template: build the chart in a helper method so colors, height, and Chart.js options stay out of the views. See `app/helpers/home_helper.rb`.
- Chart data must be prepared outside the view as well — a dashboard object under `app/models/dashboard/` receives an already-scoped relation and returns ready-to-plot hashes (see `app/models/dashboard/sales.rb`). Labels inside these hashes are user-facing, so they go through `I18n.t`/`I18n.l` like any other string.
- Chart.js plugins are registered once in `app/javascript/charts.js`. `chartjs-plugin-datalabels` is registered there but disabled by default (`Chart.defaults.plugins.datalabels.display = false`); a chart opts in through its own `library: { plugins: { datalabels: { display: ... } } }`. Never enable it globally — a number on every bar of a time series is noise.
- A horizontal ranking with one series and long names opts into the `stackedLabels` plugin of `app/javascript/charts.js` with `library: { plugins: { stackedLabels: { display: true } } }` and `STACKED_RANKING_BAR_HEIGHT` per row. When the longest name does not fit beside the bars (a phone), the plugin writes each name above its bar, breaking it after the `→` when one line is not enough; `ranking-chart` follows the same layout when it finds the clicked row. Without it Chart.js cuts the beginning of the name.
- Series colors come from the palette constants at the top of the chart helper, never inline hex in a template. A single-series chart uses the brand blue; an ordinal breakdown (time windows) uses one blue ramp from darkest (most recent) to lightest; a categorical breakdown uses blue/orange, which stays readable for colorblind users. Gross and net freight are the exception: gross is always the brand blue and net is always red (`DANGER_RED`), in every chart. The period comparison of the freight ranking is the other exception: the current period is the brand blue and the previous period is green (`SUCCESS_GREEN`). The previous period follows the filtered period (`Dashboard::Freight#comparison_unit`): a Sunday-to-Saturday week compares with the previous week, a period starting on the 1st inside one month with the same days of the previous month, and any other interval with the same number of days right before it; titles, legends and column headers are named after that unit. While the filtered period is still running (it covers today and ends after it), the comparison runs from its start up to today (`Dashboard::Freight#compared_period`, today included and marked as in progress) and the previous period keeps only the same days of that unit, so a month or a week in progress is never compared with a whole one.
- The goal gauges (`goal_gauge` in `GoalsHelper`) are a third exception to the palette: their zones follow the goal status — red (`DANGER_RED`) below 90%, yellow (`WARNING_YELLOW`) up to 100% and green (`SUCCESS_GREEN`) above it — on a half doughnut whose needle is drawn by the `goalGauge` plugin of `app/javascript/charts.js`. The plugin draws nothing unless the chart passes `library: { plugins: { goalGauge: { value:, max:, color: } } }`.
- Chartkick applies 50% opacity to non-stacked bar fills. When a solid bar is wanted, set it explicitly via `dataset: { backgroundColor: ... }`.

## Testing Conventions

- **Never write controller specs or request specs.** The project has no `spec/controllers` and no `spec/requests` directory, and no spec may be tagged `type: :controller` or `type: :request`. Controller behaviour is covered through the screens that reach it. The suite is made of four kinds of specs only:
  - **End-to-end specs** (`spec/features/`): the whole stack driven by Capybara, the way a user reaches it — navigation, forms, permissions, turbo updates, PDF exports and multi-tenant isolation.
  - **Unit specs** (`spec/models/`, `spec/forms/`, `spec/command/`, `spec/helpers/`, `spec/lib/`, `spec/mailers/`, `spec/db/`, `spec/migrations/`): a single class in isolation — validations, scopes, calculations, state transitions and error messages. Every model, form object and command must be covered by one — an abstract base class through the specs of its subclasses.
  - **JavaScript unit specs** (`spec/javascript/`, `*.test.js`): a Stimulus controller or a plain JS module in isolation, run by `bun test` on top of happy-dom (`bunfig.toml` preloads `spec/javascript/setup.js`). Mount the controller on a fixture DOM, drive it through clicks and value changes, and stub the Turbo/network edges (`window.Turbo`, `turbo:frame-load`) instead of reaching Rails.
  - **Regression specs**: every bug fix ships with a spec that fails without the fix, written as an end-to-end spec when the bug is visible on a screen and as a unit spec when it lives inside a class. Name the example after the behaviour that broke, never after the ticket.
- The CI runs the suite with `parallel_rspec`, one database per process (`TEST_ENV_NUMBER`), and splits the files by the runtime recorded in `tmp/parallel_runtime_rspec.log` (`.rspec_parallel`). A spec must not depend on the order of the files or share state with another process: write temporary files under a unique name and let the server bind a free port.
- Behaviour that has no visible control on a screen (a status code, a redirect, a turbo stream, a route that must not exist) is still covered end-to-end from a feature spec, using the Capybara driver directly instead of a request spec:
  ```ruby
  page.driver.submit :delete, customer_path(customer), {}      # non-GET actions
  page.driver.header('Accept', 'text/vnd.turbo-stream.html')   # turbo stream responses
  expect(page.status_code).to eq(404)
  expect(page.response_headers['Content-Disposition']).to include('inline')
  ```
- Assert a PDF export from a feature spec by visiting the `.pdf` path and reading the text of the generated document with `PDF::Inspector::Text.analyze(page.body).strings.join`.
- Do not add comments to any file unless explicitly requested via prompt. This applies to all file types (Ruby, JS, ERB, etc.).
- Whenever a feature flag needs to be enabled in a test, add it to the test metadata after the description using `flipper: :feature_name` to indicate that the feature flag is enabled for that test.
- Write `context`, `scenario` and `it` descriptions in English.
- Prefer organizing feature specs with `context` blocks that create the factories needed for that scenario before defining the examples.
- When a test scenario depends on persisted records (for example, `create(:tenant)`), create these records outside the `scenario` block, preferably inside a dedicated `context` using `let!` (or `before`) and keep a test variable for reuse in the scenario.
- When validating data rendered in HTML tables, prefer using `html_table_to_rows` to assert the listed rows instead of relying only on generic page text checks. Always check the content using `expect(html_table_to_rows).to eq(....)`.
- When validating data rendered in HTML dt, dl and dd, prefer using `dl_to_hash` to assert the listed items instead of relying only on generic page text checks. Always check the content using `expect(dl_to_hash).to eq(....)`.
- Every new e-mail flow must include a mailer preview in `spec/mailers/previews`.
- In tests that trigger e-mail sending, always assert whether the e-mail was sent or not (for example, checking `ActionMailer::Base.deliveries.count` changes).
- When testing listing screens, always verify the total count of records in the database matches the number of records created in the test context. Use `Model.count` or `expect(Model.count).to eq(N)` alongside `html_table_to_rows` assertions.
- When testing the show screen of a record, use `dl_to_hash` to verify every attribute displayed matches the value stored in the database for that record.
- In all create and edit scenarios, after a successful form submission always verify the persisted record's attributes in the database (e.g., `record = Model.last; expect(record.field).to eq(value)`) and check the count change (e.g., `.to change(Model, :count).by(1)`).

## View and Helper Patterns

- **Every screen must be built mobile-first.** Most of our customers reach the system from a phone, so the small screen is the baseline and larger screens are progressive enhancements:
  - Write the base markup and styles for the phone, then widen the layout with breakpoint classes (`col-12 col-lg-6`, `d-none d-lg-table-cell`, `flex-column flex-md-row`). Never design for the desktop first and patch the phone afterwards.
  - In stylesheets, the rule without a media query is the mobile style; larger screens are added with `@media (min-width: ...)`. Do not use `max-width` media queries to undo a desktop style.
  - Listing tables keep only the essential columns on a phone (identity, status, actions) and reveal secondary columns from `md`/`lg` up with `d-none d-md-table-cell`/`d-none d-lg-table-cell`. Row actions go through `responsive_actions_menu`, which collapses into a dropdown on small screens.
  - Header actions, form footers and filter buttons must wrap or stack instead of overflowing; the page must never scroll horizontally on a 360px-wide screen.
  - Inputs use the proper `as:`/`inputmode`/`autocomplete` (`as: :email`, `as: :tel`, …) so the phone opens the right keyboard.
  - Feature specs for a new screen should exercise it on a phone viewport as well (`use_mobile_screen` in a `js: true` example) whenever the layout changes between breakpoints.

- Whenever the property name being passed to a render (or any method) is the same as the local variable name, use the hash value omission syntax. This format is not valid if the passed variable is an instance variable.
  ```erb
  <%# Correct %>
  <%= render 'row', foo: %>
  <%= render 'row', foo: @foo %>

  <%# Wrong %>
  <%= render 'row', foo: foo %>
  ```

- Do not use plain text in Portuguese (or any language) directly in the views or application code for labels, placeholders, or any user-facing text. Always use the internationalization files and fetch them via `t()` (I18n) or `Model.human_attribute_name(:attribute)`.
- **NEVER USE the `default:` parameter in an I18n `t()` call! We already have `.yml` files for this. Always properly define the translations in the locale files.**

- Regarding icons, always call the `icons(:name_icon)` helper method. If the icon name contains dashes, use `icon(:'name-icon')`.

- Every page title (the `page-header`/`page-title` markup at the top of a screen) must be rendered through the `page_header_tag` helper (`app/helpers/application_helper.rb`) instead of hand-rolled HTML. This applies to **every** screen — `index`, `show`, `new`, and `edit` alike — with no exceptions. Never write a raw `<h1 class="page-title">` outside of the helper: the `.page-title` CSS rule is scoped as `.page-header .page-title`, so a hand-rolled `h1.page-title` without the `.page-header` wrapper silently falls back to Bootstrap's default heading styles (larger, lighter weight) instead of the app's title style. This keeps the title structure consistent across screens and avoids drift when the markup needs to change. Pass a block for `page-actions` buttons/links, `subtitle:` for a secondary line under the title, `note:` for a small italic line under the subtitle (e.g. the last Atua sync on the dashboard), and `back_path:`/`back_title:` when the header needs a back button (typically on `show`/`edit`/`new` pages with a breadcrumb). Example usage:
  ```erb
  <%# Simple title, no actions %>
  <%= page_header_tag t('.title') %>

  <%# Title with actions %>
  <%= page_header_tag t('.title') do %>
    <%= link_to_filters('#filtersModal', class: 'btn btn-outline-secondary') %>
    <%= create_button(t('.new_feature')) %>
  <% end %>

  <%# Show page with breadcrumb + back button %>
  <%= page_header_tag @feature.name, back_path: features_path, back_title: t('.back'), wrapper_class: 'mb-0' do %>
    <%= link_to edit_feature_path(@feature), class: 'btn btn-outline-secondary' do %>
      <%= icon(:pencil, class: 'me-2') %>
      <%= t('shared.edit') %>
    <% end %>
  <% end %>
  ```

- The authentication screens rendered with the `bare` layout (login, password recovery, account confirmation — the Devise views and `users/confirmations`) have no `page-header`: their title is rendered through the `auth_header_tag` helper (`app/helpers/application_helper.rb`) instead, with `subtitle:` for the line under it. Never hand-roll `<h2 class="auth-title">` in these views:
  ```erb
  <%= auth_header_tag t('.heading'), subtitle: t('.subheading') %>
  ```

- The "add" button of a screen must always be rendered through the `create_button` helper (`app/helpers/application_helper.rb`) instead of a hand-written `link_to` with the `plus-circle` icon. It only takes the title; the path defaults to `new_<controller>_path`, and a second argument overrides it when the route does not follow that convention:
  ```erb
  <%# Correct %>
  <%= create_button(t('.new_feature')) %>
  <%= create_button(t('.new_feature'), new_account_feature_path(@account)) %>

  <%# Wrong %>
  <%= link_to new_feature_path, class: 'btn btn-primary btn-primary-action btn-round' do %>
    <%= icon(:'plus-circle', class: 'me-2') %>
    <%= t('.new_feature') %>
  <% end %>
  ```

- Always prefer Rails view helpers over raw HTML tags. Use `link_to` instead of `<a>`, `button_tag` instead of `<button>`, `content_tag` instead of manually writing HTML tags in helpers. This keeps views consistent and idiomatic Rails. Example:
  ```erb
  <%# Correct %>
  <%= link_to t('.label'), some_path, class: 'page-link' %>

  <%# Wrong %>
  <a href="<%= some_path %>" class="page-link"><%= t('.label') %></a>
  ```

- Do not create local ERB state variables inside view templates for control flow or presentation state. Do not assign instance variables or calculate state directly in the views (e.g., `<% @active_count = ... %>` or `<% active_count = ... %>`). Always calculate these values in the controller and pass them as instance variables. Keep complex presentation logic in helpers, form objects, presenters, and controllers.

- Whenever a view needs conditional logic (`if`/`else`, `case`/`when`, ternaries used to branch business rules) to decide what to display, never write it inline in the template. Extract it into a helper method and call that method from the view instead. This keeps the view layer free of business rules and readable as pure presentation.
- Whenever adding a table to list records in the system, follow this structure.
- In `index.html.erb`, compare the related collection and, when records exist, render `_table.html.erb`, passing the collection to that partial.
- Split the table into dedicated partials:
  `'_table.html.erb'`: contains the full table structure, including the `<table>` tag.
  `'_row.html.erb'`: contains the row content rendered inside `<tbody>`.
- In `index.html.erb`, use `@collection.any?` to decide whether to render the table partial. If the collection is empty, render `<%= render 'shared/no_content' %>`.
- `_table.html.erb` must be responsible for rendering the collection rows by calling `_row.html.erb`. Always use `Model.human_attribute_name(:attribute)` for table column headers when the table is linked to a model collection.
- **Every table created in the system must be paginated** — listing screens, dashboard rankings, breakdowns, tables inside cards or tabs, and tables built from arrays alike. A long table without pages is hard to read, especially on a phone:
  - Build the collection in the controller with `listing_page` (`ListingExport`), which paginates a relation with `.page(params[:page])`, wraps an array with `Kaminari.paginate_array`, and skips pagination for the `pdf`/`xlsx` exports so they keep every row.
  - Render `<%= paginate collection %>` at the end of `_table.html.erb`, below the `<table>`.
  - Sort and filter before paginating (`apply_scopes`/`apply_sort` first, then `listing_page`), so each page shows the right slice of the whole sorted result. A total or summary row (e.g. Terceiro, Sem grupo) is computed over the whole collection, never over the current page.
  - When a screen shows more than one paginated table, give each one its own page parameter (`param_name:` in `.page`/`paginate`), so paging one table does not move the others.
  - Paging must keep the other query parameters of the screen (filters, sort, month, grouping).
- `_row.html.erb` must receive a single collection item and render the table row for that item.
- If the table has selection menus for edit, delete, or any other action, use the `responsive_actions_menu` class, passing to it a helper method responsible for returning the menu items.
- Create a helper for this functionality when one does not already exist. Follow this structure:

```ruby
module FeatureNameHelper
  def feature_name_menu(feature_name)
    menus = []

    # Always verify permissions before adding a menu item
    menus << feature_name_show_menu(feature_name) if can?(:read, feature_name)
    menus << feature_name_edit_menu(feature_name) if can?(:update, feature_name)
    menus << feature_name_destroy_menu(feature_name) if can?(:destroy, feature_name)

    menus
  end

  private

  def feature_name_edit_menu(feature_name)
    Menu.new(name: :edit, record: feature_name, url: feature_name_path(feature_name.id), icon: :pencil)
  end

  def feature_name_destroy_menu(feature_name)
    Menu.new(
      name: :destroy,
      record: feature_name,
      url: feature_name_path(feature_name.id),
      icon: :'x-circle',
      data: {
        turbo_confirm: t('feature_name.index.confirm_destroy'),
        turbo_method: :delete,
      },
    )
  end
end
```

- Every destroy action menu item **must** include `data: { turbo_confirm: t('...confirm_destroy'), turbo_method: :delete }`. This ensures the user is always prompted before any deletion. Never omit `turbo_confirm` from a destroy menu.
- Use other views in this pattern to development a new view.
- Use this pattern for every screen that has options/actions in listing tables, because it keeps the UI responsive for both web and mobile.

- Listing tables are sorted on the server through a link in the `<th>`, with the sort kept in the URL (`?sort=name&direction=asc`) and Kaminari paginating the sorted relation:
  - Whitelist each column in the model with `include Sortable` and `sortable :name` (pass a lambda for a computed column). Text columns are compared accent and case insensitively.
  - In the controller, replace `.order(...)` with `apply_sort(relation, ...)`, passing the default order, which must end in a unique column so pagination stays stable. Pass `except:` for a column the user may not see.
  - Render the header with `sortable_header(label, :column)`, using `first_direction: :desc` for monetary columns. Filter forms keep the sort through `<%= sort_fields %>`, and a screen whose sortable columns are hidden on a phone adds `sort_menu(columns)` to the table card header.
  - Listings sort by name, except the dashboard and CT-e screens, which also sort by customer/driver, gross and net, and the manifest screen, which sorts by gross and net freight per km.

- The last column of every listing table (the actions column) must always be right-aligned. Set `class: "text-end"` on both the `<th>` and `<td>` of the actions column.

- Whenever a listing screen requires filters, use a Bootstrap Modal. The modal is rendered via a `_filters.html.erb` partial. Add a filter button using the `link_to_filters` helper (which renders a funnel icon) with `btn-outline-secondary` style, positioned to the left of the insert/new button. The modal must contain a `form_with` that submits a GET request to the index action, passing the filter parameters. For status select fields in filters, always use `Model.statuses` to populate the options (e.g., `Passport.statuses`). All filter modals must follow the standardized layout:
  - Use `modal-header border-bottom-0 pb-0` with an `h5` title and the `filter` icon.
  - Action buttons (Apply/Clear) must be located inside the `modal-body` at the bottom, using a `d-flex flex-column gap-2 mt-4` container.
  - Input fields should use `bg-light` class for better contrast.
  - Labels should use `fw-medium` class for consistency.

- A Select2 (`components/select2`) always opens over the element that contains it and always downwards, never upwards, inside a modal or on a page, so its list is never cut or squeezed:
  - `select2_controller.js` places the list with `position: fixed` (`.select2-dropdown` in `_select2.scss`), at least 320px wide where the screen allows it. When there is no room below the field, it scrolls the modal or the page, adding a temporary space at its end while the list is open. Never bring back the upward opening of the `hotwire-select2` package nor `position: absolute`.
  - Never work around a cut list in a screen with a fixed height, `overflow`, `z-index` or extra padding: fix the shared controller or stylesheet.
  - Never put a `transform`, `filter`, `backdrop-filter`, `perspective` or `contain` on an open modal or on another container of a Select2: it changes the origin of `position: fixed` and misplaces the list.
  - Open a Select2 of a modal in a `js: true` feature spec with `expect_select2_over_modal` (`spec/support/select2.rb`) when the layout of that modal is not the usual one of the filters.

- When formatting CPF and CNPJ input fields, always use the Stimulus `mask` controller with the specific patterns. The standard implementation is: `data: { controller: 'mask', mask_pattern_value: %w[000.000.000-00 00.000.000/0000-00] }`. Do not use arbitrary string masks like `mask: 'cpf_cnpj'`. When the field only accepts a CPF (e.g. a driver's `legal_id`, validated as CPF by its form object), use the CPF pattern alone: `mask_pattern_value: %w[000.000.000-00]`.

- Do not use inline styles (`style="..."`) in view templates or helpers. Always prefer using Bootstrap classes (e.g. `d-none` instead of `display: none`, grid classes for widths). If a custom style is needed that cannot be achieved with Bootstrap utilities, define it in a stylesheet file.

- Do not use plain `<div>` tags without classes in view templates. If a `<div>` does not require a class for styling or layout (like Bootstrap grid or utility classes), it likely shouldn't exist.

- The form that uses the autocomplete component must always be a `simple_form_for`. Do not use `form_with` directly when you need an autocomplete field. Example: `<%= f.input :customer_id, as: :autocomplete, collection: @customers %>`

- Whenever a listing screen includes summary statistics (count cards) at the top, always use the `counter_card` helper method. This ensures consistent styling, colors, and layout across the platform. The helper accepts a Bootstrap theme type, a label, and a value.
  - Use `success` for active records.
  - Use `danger` for inactive/deactivated records.
  - Use `dark` for total/general counts.
  - Use `warning` for counts of records that need attention (alerts, pending items).
  - Use `primary` for monetary or km metrics on dashboards.
  - When a monetary card is the sum of other cards on the same screen, the total stays `primary` and each part uses its own accent kind from `$counter-accent-colors` (`purple`, `orange`, `cyan`, `pink`, `teal`) with a matching `icon:`, so the parts can be told apart.
  - All card elements (border, label, and value) will automatically use the themed color.

  Example usage:
  ```erb
  <div class="row g-3 mb-4">
    <%= counter_card(:dark, t('.total'), @collection.size) %>
    <%= counter_card(:success, t('.active'), @active_count) %>
    <%= counter_card(:danger, t('.inactive'), @inactive_count) %>
  </div>
  ```

- Totalizer cards (e.g., `totalizer_card` or sum aggregations) must always be placed at the bottom of the page content (e.g., below the main list or table) when requested, so users can view the totals after the listed items.

- Whenever displaying a status badge in a listing table (like active/inactive/invited states), always use the `status_badge` helper method. It expects the translated status text and a Bootstrap theme type (`:success`, `:danger`, `:warning`, etc.).
  
  Example usage:
  ```erb
  <% if item.active? %>
    <%= status_badge(t('.active'), kind: :success) %>
  <% else %>
    <%= status_badge(t('.deactivated'), kind: :danger) %>
  <% end %>
  ```

- In all forms, fields must stack vertically (one below the other) on mobile and iPad screens. To achieve this, always use `col-12` as the base grid class and apply `lg` breakpoints (e.g., `col-lg-4`, `col-lg-6`) for horizontal layouts on larger screens. The specific grid layout for web (desktop) views is up to the software engineer implementing the feature.

- **Data filled in automatically always comes from the server through a Turbo request, never from JavaScript.** When choosing a value fills in, suggests or reloads another field (the origin city from the customer, the products of a group, any other data of the system), the rule and the data stay in Rails, for security and to keep the automated tests cheap:
  - Wrap the dependent field in a `turbo_frame_tag` (or answer with a `turbo_stream` when several parts of the page change) and render it again from an action that checks the permission with `authorize!` and reads everything through `current_tenant`. The rule lives in a model or a form object, covered by a Ruby unit spec and a feature spec.
  - Trigger the request with the shared `dependent-frame` Stimulus controller, which only reloads the frame with the chosen value and the current ones of the fields listed in `selected_param`. Never create a Stimulus controller that decides or writes the value of a field, and never send a map or a JSON of suggestions to the browser in a `data-*` attribute.
  - The request carries only the ids and codes it needs, never personal data in the query string, and the server decides whether a value the user has already chosen is kept.
  - Stimulus stays for behaviour of the interface only: masks, showing or hiding fields, and totals calculated from what the user typed on the screen.
  - The origin city of a shipment is the reference (`CargoShipmentsController#origin_city`, `CargoShipmentForm#suggest_origin_city` and `cargo_shipments/_origin_city_field.html.erb`).

- Modals injected dynamically via `turbo_stream` (e.g. `turbo_stream.update` from a controller action) must always target the `remote-container` div declared in `app/views/layouts/application.html.erb`, never a page-local container (e.g. an empty `<div id="modals"></div>` inside a specific view). `remote-container` sits as a direct sibling at the body level, so the modal's fixed positioning and backdrop aren't broken by an ancestor with `overflow`/`transform` inside the page content. Do not create per-page modal mount points; reuse `remote-container` instead. Prefer `turbo_stream.update` over `append`/`replace` for this target, so a repeated response (e.g. a re-submitted validation error) swaps the modal in place instead of stacking duplicate elements.

- Every modal (static or injected via `turbo_stream`) must be built with the `components/new_modal` layout partial (`app/views/components/_new_modal.html.erb`) instead of hand-rolled `modal fade`/`modal-dialog`/`modal-content` markup. It already wires up the shared Stimulus `modal` controller, the header/close button, and an optional footer, so individual features never need to write their own JS to open or close a modal. Usage:
  ```erb
  <%= render layout: 'components/new_modal',
             locals: { id: 'my_modal', title: t('.title'), auto_show: true, show_footer: false } do %>
    modal body content
  <% end %>
  ```
  - Pass `auto_show: true` when the modal is injected via `turbo_stream` and must open as soon as it's rendered (this sets `data-modal-auto-show-value`, read by the `modal` Stimulus controller's `connect()` — no bespoke controller needed). Leave it `false`/omitted for modals that already sit in the page and are opened via a trigger (`data-bs-toggle="modal" data-bs-target="#my_modal"`).
  - Closing is handled by Bootstrap's native `data-bs-dismiss="modal"` data-api (already loaded globally in `app/javascript/application.js`); don't write a controller action for it.
  - Use `show_footer: false` when the modal's action buttons live inside its own form (as with `estimate_items/_missing_customer_modal.html.erb`); otherwise the component renders a default footer with a Cancel button. To render custom footer content instead, wrap it in `content_for :footer do ... end` inside the block — the partial exposes it via `yield :footer`.
  - Pass `modal_class:` to add a class to the outer `.modal` element when a modal needs its own look (backdrop, colors, buttons), and `dialog_class:` to add a Bootstrap size class to `.modal-dialog` (`modal-lg`, `modal-fullscreen`). Style the new class in a stylesheet scoped under it, never by editing the shared component or the global `.modal` rules. The attachment lightbox (`maintenance_order_attachments/_carousel.html.erb`, `.attachment-lightbox` in `_components.scss`) is the reference: `modal_class: 'attachment-lightbox'` with `dialog_class: 'modal-fullscreen'`.
  - See `app/views/estimate_items/_missing_customer_modal.html.erb` and `app/views/estimate_items/missing_customer.turbo_stream.erb` for a full reference implementation (`turbo_stream.update` + `auto_show: true`).

## Deploy

Production runs on a VPS from `deploy/compose.yaml`, behind Traefik, and every push to `production` deploys through `.github/workflows/publish.yml`, which copies `deploy/` to the VPS and runs `deploy/release`. The `web` service is replaced by `docker rollout` with no downtime: the new container starts next to the old one, receives traffic once its `/up` healthcheck passes, both serve together for 60 seconds, and then the old one is drained (`tmp/drain` makes `/up` answer 503, so Traefik stops routing to it) and stopped. Setup and the first deploy are documented in `docs/deploy/configuracao.md`.

Because two versions of the app serve at the same time during every deploy, the code must stay compatible with the version before it:

- **Migrations must be backward compatible.** They run before the new container starts, while the old one is still serving. Adding a table, a nullable column or a column with a default is safe; removing or renaming a column or table, or adding `NOT NULL` without a default, breaks the running version. Split those changes over two deploys (expand/contract): first add the new structure and make the code stop using the old one, and only in a later deploy drop it. Ignore a column being removed with `self.ignored_columns` in the first deploy.
- **Seeds must be idempotent**, since `db:seed` runs on every boot of the `web` container (`find_or_create_by!`, never a bare `create!`).
- **Jobs must accept the arguments of the previous version.** A job enqueued by one version can be performed by the other. Add new arguments as optional keywords, and keep a renamed or removed job class around for one deploy.
- **Never add `container_name` or `ports` to the `web` service**: `docker rollout` needs two containers of it at once. Only Traefik publishes ports.
- **The Evolution API services (`evolution`, `evolution-db`, `evolution-redis`) are never rolled out.** WhatsApp keeps one session per instance, so two `evolution` containers would fight over it: `deploy/release` recreates them with `docker compose up -d --no-deps`, which only replaces a container whose image or configuration changed. They keep a fixed image tag and `deploy.resources.limits`, publish no ports, and only `evolution` has Traefik labels, on its own `evolution` router for `evolution.${APP_DOMAIN}`, with no IP restriction: the global `api_key` is what protects the API and the manager, so it must be a long random secret. Every variable `deploy/compose.yaml` reads is listed, without values, in `deploy/.env.example`; the guide is `docs/copiloto/infra.md`.
- **The backup runs outside Rails.** `deploy/backup` (cron of the VPS, twice a day) dumps both databases with the `pg_dump` of their own containers, the Redis and the sessions of the Evolution API, `storage/` and the `.env`, and sends them encrypted by restic to a Cloudflare R2 bucket used only for this. `deploy/backup_verify` restores the last dump every month in a temporary Postgres. A snapshot gets the `complete` tag only after every step succeeds, and old backups expire only then. The keys live in `backup.env` on the VPS (names in `deploy/backup.env.example`), never in the `.env`, which the `web` container receives, nor in the credentials. The Redis of the Evolution API holds the encryption keys of the WhatsApp session, so it is not a disposable cache. A new volume, database or stateful service needs its step in `deploy/backup` and its restore in `docs/deploy/backup.md`, and a new script of `deploy/` needs its path in the copy step of `publish.yml`.
- **`/up` (`HealthController`) is the deploy healthcheck.** Keep it public, fast and free of authentication.

## Excel Exports

- Listings are exported to `.xlsx` by the `xlsx_export` service (`xlsx_export/`, Rust: axum + rust_xlsxwriter). Rails keeps every business rule (tenant, permissions, filters, sort, I18n) and sends typed rows over HTTP; the service only renders the workbook and never touches the database. The plan and the HTTP contract are in `docs/exportacao_excel/planejamento.md`.
- To export a listing: `include Exportable` in its model, pass the unpaginated relation to `respond_with_listing(xlsx: @collection)` (the `ListingExport` concern; build the collection with `listing_page`, which skips pagination for `pdf`/`xlsx`), and render `xlsx_export_button` next to `pdf_export_button`.
- `Exportable` exports every column of the table except `id`, foreign keys (`*_id`), `tenant_id`, `atua_import_id`, `raw_data`, `*_digits` and the credentials listed in `Exportable::SENSITIVE_COLUMNS`. Never export an id. `_cents` columns become money, `*percentage` columns percentages, enums their translated value and arrays a comma-separated text.
- Every exported column needs a header under `activerecord.attributes.<model>.<column>` (without the `_cents` suffix for money); cover it with a spec on `Export::Column#translated?`.
- A column the screen computes or an association shown by name is declared in the model with `export_field :name, :type { |record| ... }` (header from `activerecord.attributes.<model>.<name>`). A field named after a `<name>_id` foreign key takes its place in the sheet; the others are appended after the table columns. Preload the associations the fields read in the controller.
- Columns the user may not see on the screen leave the spreadsheet too: pass a lambda, e.g. `respond_with_listing(xlsx: -> { Export::Sheet.for(@collection, name: t('.title'), except: %w[net]) })`. Values that come from the controller (counts by id) or rows that are not records (the BI dashboards) are built by a `*_xlsx_sheet(s)` helper with `Export::Sheet.new(name:, columns:, rows:)` and `xlsx_field(header, type) { |row| ... }`, called through `helpers.` in that lambda.
- A screen without a PDF passes `respond_with_listing(pdf: false, xlsx: ...)`.
- The button and the `.xlsx` format follow only the access rules of the listing: there is no feature flag for the Excel export.
- Feature specs that download a spreadsheet are tagged `:xlsx_service` (boots `bin/xlsx_export`, built by `bin/setup`) and read it with `downloaded_xlsx_rows`/`downloaded_xlsx_records`.
- The service runs as the `xlsx` service of `deploy/compose.yaml`, reachable only inside the Docker network at `XLSX_EXPORT_URL`, authenticated by `XLSX_EXPORT_TOKEN`. `XlsxExport.url` falls back to `http://localhost:4000` only in development and test; in production a missing URL raises `XlsxExport::ConfigurationError` instead of silently calling localhost. Never publish its port or add Traefik labels to it. Contract changes go to a new `/v2/...` endpoint while `/v1` stays for at least one deploy, since two versions of `web` serve at the same time.

## Error Tracking

- Production errors are reported to Sentry (`sentry-ruby` + `sentry-rails`, configured in `config/initializers/sentry.rb`). Setup is documented in `docs/sentry/configuracao.md`.
- The team's Discord channel is notified by the app itself through a webhook: `Discord::ErrorSubscriber` (`lib/discord/`) subscribes to `Rails.error` in production and calls `Discord::NotifyErrorCommand`, throttled to once per hour per error. The webhook URL lives in `Rails.application.credentials.dig(:discord, :error_webhook_url)` — never write it in code, specs or docs.
- GoodJob does not report job errors to `Rails.error`, so a failure the team must act on is notified explicitly. When `Atua::ImportReportJob` uses up its retries, `Atua::NotifyImportFailureCommand` builds an `Atua::ImportFailedError` and sends it to Discord on every occurrence, with no throttling. The job then raises it, so GoodJob records the job as failed. An error that is not retried (login, verification code, configuration, layout) goes through `Atua::NotifyImportBlockedCommand`, at most once an hour for each tenant and reason. Check `Discord.enabled?` (production with a configured webhook) before calling `Discord::NotifyErrorCommand` directly.
- The DSN comes from `ENV['SENTRY_DSN']`, falling back to `Rails.application.credentials.dig(:sentry, :dsn)`. Reporting only runs in `production`.
- `BaseController` and `Admin::BaseController` attach the signed-in user id (and the `tenant_id` tag) to every event, both in Sentry and in the `Rails.error` context. Never send e-mails, names or other personal data to Sentry (`send_default_pii` stays `false`).
- To report a handled error, use `Rails.error.report(error)` instead of calling `Sentry` directly, so the code does not depend on the tracker.

## Admin Namespace

The application is served from two subdomains, both derived from `config.x.domain` in `config/application.rb`:

- `River::APP_SUBDOMAIN` (`app`) — the full product: the logistics screens plus the maintenance and HR modules, reachable at `config.x.app_host`. Only users with read access to the `app` resource enter it (owners have it through every resource).
- `Transjrbi::LOGISTICS_SUBDOMAIN` (`logistica`) — the logistics product used by our customers' teams, reachable at `config.x.logistics_host`. It is the default host: the bare domain, the Devise e-mails and the feature specs point to it.
- `River::ADMIN_SUBDOMAIN` (`admin`) — the internal back office, reachable at `config.x.admin_host`.

- `Transjrbi::MAINTENANCE_SUBDOMAIN` (`manutencao`) — the workshop's maintenance module, reachable at `config.x.maintenance_host`.
- `Transjrbi::HR_SUBDOMAIN` (`rh`) — the HR module, reachable at `config.x.hr_host`.
- `Transjrbi::DOCS_SUBDOMAIN` (`docs`) — the user documentation portal, reachable at `config.x.docs_host`.

Each subdomain gets its own `constraints subdomain: ...` block in `config/routes.rb`, and the admin block wraps a `namespace :admin, path: '/'` so the back office lives at the root of its own subdomain (`admin.<domain>/`, `admin.<domain>/login`, …). Both hosts are whitelisted in `config.hosts` (`config/environments/production.rb`); locally they resolve through `app.localhost` / `logistica.localhost` / `admin.localhost` with no extra setup.

On the VPS every host is served by Traefik (`deploy/compose.yaml`): the `web` service's router matches `app`, `logistica`, `admin`, `manutencao`, `rh` and `docs` under `${APP_DOMAIN}` and Traefik issues a Let's Encrypt certificate for each one. A new subdomain needs its DNS record pointing at the VPS and its own `Host(...)` in that router rule. The only host outside that rule is `evolution.${APP_DOMAIN}`, served by the `evolution` router (see Deploy) and not an app subdomain; any other host gets Traefik's 404.

### Maintenance Subdomain

The maintenance subdomain serves only the maintenance module (work orders, workshop employees, suppliers), the vehicles registration and the WhatsApp conversations — never the truck groups or any other logistics screen. It uses the same `User` login, the `application` layout and the same styles:

- Devise and the password screens are served on every app subdomain, and `vehicles` on `app`, `logistica` and `manutencao`; the maintenance routes live in the `[APP_SUBDOMAIN, MAINTENANCE_SUBDOMAIN]` block, and the `MAINTENANCE_SUBDOMAIN` block holds only its root (`MaintenanceHomeController`), which redirects to the first maintenance screen the user can read.
- The sidebar comes from the `maintenance` key of `config/menu.yml` (`sidebar_menus` in `MenuHelper`). The `logistica` sidebar has no maintenance entry; on the `app` host the module shows up as the Manutenção group.
- `BaseController#current_ability` builds `Ability` with `resources: Ability::MAINTENANCE_RESOURCES` on the maintenance subdomain, so links to app screens (drivers, CT-es, expenses) are hidden there. Add a resource to that list before exposing a new screen on the subdomain.
- The whole subdomain answers 404 when the tenant has the `maintenance` Flipper flag off.
- Entering the subdomain requires read access to the `maintenance` resource (owners have it through every resource). A signed-in user without it is signed out and sent back to the login screen by `require_host_module_access` (`ModuleHost`); the access to each screen is still checked by its own resource.
- Tag a feature spec with the `:maintenance` metadata so it runs against the maintenance host.

### Module Subdomains

Every app subdomain is a module host, declared in `HostModule` (`app/models/host_module.rb`) with its subdomain, the resources its screens may use (`nil` for every resource, or a lambda computed on each request), the Flipper flag that turns it on (`nil` for always on) and the access resource required to enter it (`nil` for any signed-in user). `ModuleHost` (`app/controllers/concerns/module_host.rb`), included by `BaseController`, finds the module of the request and applies the same rules to every one of them:

- The whole subdomain answers 404 when the tenant has the module's Flipper flag off.
- Entering it requires read access to its access resource (`app`, `maintenance`, `hr`); a user without it is signed out and sent to the login screen with the `errors.messages.<key>_access_denied` message. The `logistica` host has no access resource: each screen checks its own.
- `current_ability` is built with the module's resources only (`HostModule#allowed_resources`), so links to screens of other modules are hidden. The logistics resources are every active resource out of the maintenance module and HR (`Ability.logistics_resources`).
- The sidebar comes from `Menu.sidebar`, which reads the `config/menu.yml` key named after the module key. On the `app` host it is the `logistics` menu followed by a Manutenção and an RH group, built from the `maintenance` and `hr` keys, and then the screens of the `app` key, which only the `app` host shows.
- A screen served only on the `app` host has its route in the `constraints subdomain: Transjrbi::APP_SUBDOMAIN` block (so the other hosts answer 404), its menu entry under the `app` key of `config/menu.yml` and its resource in `Ability::APP_ONLY_RESOURCES`, which keeps it out of `Ability.logistics_resources`. The Gerensat API documentation (`GerensatDocsController`, resource `gerensat_docs`) is the reference.

The `app` host also serves the maintenance and HR routes (their `constraints subdomain:` blocks list `APP_SUBDOMAIN`), so every maintenance and HR controller must include `MaintenanceFeature`/`HrFeature` to answer 404 there when the tenant has the module's flag off. Their roots (`maintenance_root`, `hr_root`) stay on their own subdomains. Tag a feature spec with `:app` to run it against the `app` host; untagged feature specs run against `logistica`.

A new module subdomain needs its constant and host in `config/application.rb`, an entry in `HostModule.all`, its own `constraints subdomain:` block (add it to the shared Devise/password block), a `Host(...)` in the Traefik rule of `deploy/compose.yaml`, its DNS record, the access resource and the Flipper flag in `db/seeds.rb` when the module requires them, and a Capybara metadata tag in `spec/support/capybara.rb` unless it is the default `logistica` host.

### HR Subdomain

The HR subdomain (`rh`) serves only the HR module. It shares the `User` login, the `application` layout and the styles with the app. Its root (`HrHomeController`) redirects to the first HR screen the user can read, or shows a welcome page when there is none. Add a resource to `Ability::HR_RESOURCES` and a menu entry under the `hr` key of `config/menu.yml` before exposing a new screen on it. The module is behind the `hr` Flipper flag and the `hr` resource. Tag a feature spec with the `:hr` metadata so it runs against the HR host.

### User Documentation (docs subdomain)

The `docs` subdomain serves the documentation written for our customers' users: how to use each screen and a changelog of what changed and why. It shares the `User` login and the styles with the app, and every signed-in user reaches it (no resource and no Flipper flag). The `HostModule` entry has no resources, so no screen of another module is linked from it.

- The content lives in Markdown under `docs/usuarios/`, written in Portuguese for the business user — never credentials, infrastructure, class names or other technical details, which stay in the other folders of `docs/` and are never published. A file becomes a page (`Docs::Page`); its first `#` heading is the title, a numeric prefix (`01-inicio.md`) only orders the sidebar, and a subfolder is a sidebar group whose title comes from its `index.md`. Link to another page by its portal path (`/inicio`).
- Every change to a page needs a new changelog entry in `docs/usuarios/changelog/`, named `YYYY-MM-DD-title.md`, with a YAML front matter (`title`, `date` equal to the file name, `pages` with the slugs of the pages it touches and `reason` with why it changed) and a body with what changed (`Docs::ChangelogEntry`). `script/check_docs_changelog` (run by `script/build` and by CI) fails while a page changes without a new entry, and `spec/models/docs/changelog_entry_spec.rb` validates every real entry.
- Markdown is rendered by `Docs::Markdown` (Commonmarker, raw HTML escaped) and sanitized again by `docs_markdown` (`DocsHelper`) before it reaches a view.
- The screens live in `app/controllers/docs/` and inherit from `Docs::BaseController`, which uses the `docs` layout (the app layout with the pages in the sidebar). The other hosts link to the portal from the options menu with `from=<subdomain>`; `Docs::BaseController` keeps that module in the session (before the login redirect), and the "Voltar ao sistema" link goes back to it, falling back to `logistica` when the origin is unknown or is not a module (`HostModule#return_target?`). Tag a feature spec with `:docs` so it runs against the docs host.

### Naming Convention

Everything that belongs to the admin domain is namespaced twice — in the database and in Ruby:

- **Tables** carry the `admin_` prefix: `admin_users`, `admin_sessions`, `admin_resources`.
- **Models** live under the `Admin::` namespace in `app/models/admin/`: `Admin::User`, `Admin::Session`, `Admin::Resource`.

The prefix is wired up by `Admin.table_name_prefix` (`app/models/admin.rb`), so a namespaced model maps to the prefixed table without any `self.table_name` override:

```ruby
# db/migrate/*_create_admin_users.rb
class CreateAdminUsers < ActiveRecord::Migration[8.0]
  def change
    create_table :admin_users do |t|
      t.string :name, null: false
      t.string :email, null: false
      t.string :password_digest, null: false

      t.timestamps
    end

    add_index :admin_users, :email, unique: true
  end
end

# app/models/admin/user.rb — maps to admin_users
module Admin
  class User < ApplicationRecord
    has_secure_password
  end
end
```

Controllers, views, forms and specs follow the same namespace: `app/controllers/admin/`, `app/views/admin/`, `app/forms/admin/`, `spec/features/admin/`, `spec/forms/admin/`, `spec/models/admin/`.

### Authentication

The admin area has its own authentication, fully independent from the customer app — an `App` login never grants access to `Admin`, and vice versa. Devise is **only** used by `User` (the app side); the admin side is database-backed:

- `Admin::User` uses `has_secure_password`. There is no public sign up and no password recovery: admin users are created manually through the console or `db/seeds.rb` (guarded by the `ADMIN_USER_EMAIL` / `ADMIN_USER_PASSWORD` env vars).
- `Admin::Session` is a real record (`admin_sessions`) holding the session `token`, the request metadata and `last_active_at`. The token is stored in the Rails session cookie under `Admin::Authentication::SESSION_TOKEN_KEY`.
- Sessions expire after `Admin::Session::INACTIVITY_TIMEOUT` (30 minutes) without activity; every authenticated request calls `renew` and pushes the timer forward.
- `Admin::Authentication` (`app/controllers/concerns/admin/authentication.rb`) exposes `current_admin_user`, `sign_in_admin_user` and `sign_out_admin_user`.
- Every admin controller inherits from `Admin::BaseController`, which includes the concern, enforces the timeout and sets `Current.admin_user`. Only `Admin::SessionsController` (the `/login` screen) inherits from `ApplicationController` directly.

There is no granular authorization in the admin area yet: any authenticated `Admin::User` sees every admin screen. Do not introduce CanCan abilities there without an explicit request.

### Navigation

The admin sidebar reuses the same `Menu`/`config/menu.yml` pattern as the app. Admin entries live under the `shared.admin` key and are rendered with `Menu.find_and_wrap(:admin)` from `app/views/layouts/_admin_aside.html.erb`. Admin screens use the `admin` layout (`app/views/layouts/admin.html.erb`); the `/login` screen uses `bare`, like the app login.

### Specs

Tag an admin feature spec with the `:admin` metadata so it runs against the admin host — `spec/support/capybara.rb` swaps `Capybara.app_host` for the tagged examples:

```ruby
RSpec.describe 'Admin authentication', :admin do
  # ...
end
```

## Models

- The `# == Schema Information` annotation block (generated by `annotaterb`) must always be placed at the **end** of the file, after a blank line following the last line of code — never at the top. This applies only to models (`app/models`). Factories (`spec/factories`) and specs (`spec/**/*_spec.rb`) must not carry the annotation block at all: they are test support/test classes and don't need the schema documentation.

- Always keep constants in Models at the top of the file, right after any include/extend statements or class declarations, to improve readability and avoid scattering constants.

- Always create monetary fields in the database as `bigint` with a `_cents` suffix (e.g., `price_cents`). When manually initializing a Money object from these fields, always use `Money.from_cents` (e.g., `Money.from_cents(value)`).

- Do not use the `is_` prefix for boolean methods or variables (e.g., prefer `activated?` over `is_activated?`, `default` over `is_default`). In Ruby, boolean methods automatically use the `?` convention, making the `is_` prefix redundant and contrary to Rails conventions. Boolean database columns are not allowed at all — see the Database section.

- Never use `includes` to eager load associations. Always use `preload` instead. We avoid `includes` because its automatic strategy selection (join vs. separate query) can produce unpredictable behavior; `preload` is explicit and always issues separate queries.

Whenever we need to create specific filters for a listing, we define them as named scopes in the model. Scopes keep filter logic encapsulated, reusable, and easy to test independently of the controller.

```ruby
class Feature < ApplicationRecord
  # Use Arel `matches` for case-insensitive text search (ILIKE).
  # Always wrap with `sanitize_sql_like` to prevent injection via LIKE wildcards.
  scope :by_name, ->(name) { where(arel_table[:name].matches("%#{sanitize_sql_like(name)}%")) }
end
```

## Database

- **Never create a boolean column.** A yes/no state is stored as a nullable `datetime` named `<state>_at`, and the model exposes it with `time_based_flag` (`activated_at` → `activated?`, `activated=`, `.activated`, `.not_activated`). Form objects may still have a virtual boolean attribute (`attribute :active, :boolean`) for the checkbox, and persist it as `activated: active`.
- The active/inactive status of a record is always `activated_at`, never an `active` boolean. Include the `Activatable` concern (`app/models/concerns/activatable.rb`), which declares `time_based_flag :activated, scheduled: false`, the `by_status` scope and an active-by-default `activated_at`. `scheduled: false` makes `.activated` mean "`activated_at` is present", so a spec that travels back in time does not see the record as inactive.
- When the column is added to an existing table, give it `default: -> { 'CURRENT_TIMESTAMP' }` so the version still serving during the deploy keeps creating active records (`Activatable` makes an explicit `activated_at: nil` on create still be saved as nil).
- The boolean `active` columns of `suppliers`, `workshop_employees`, `maintenance_parts` and `maintenance_services` are legacy: migrate them to `activated_at` with expand/contract when they are touched, and never copy that pattern.

- Every enum created in the database must have the `_type` suffix. This applies both to the column that holds the enum and to the PostgreSQL enum type backing it, so the column reads as a type discriminator and stays consistent with the existing ones (`user_type`, `estimates_owner_type`, `name_type`).

  ```ruby
  class CreateSalesConfigurations < ActiveRecord::Migration[8.0]
    def change
      create_enum :sales_configuration_name_type, %w[treatment work_order sale]

      create_table :sales_configurations do |t|
        t.references :tenant, null: false, foreign_key: true, index: { unique: true }
        t.enum :name_type, enum_type: :sales_configuration_name_type, null: false, default: 'sale'

        t.timestamps
      end
    end
  end
  ```

- Never create migration files manually — always generate them with `bundle exec rails g migration ...`.

- The schema information block (`# == Schema Information`) is generated automatically by the `annotaterb` gem and **must always sit at the end of the file, never at the top**. This applies to models (`app/models/**`) only. Never write or move these blocks by hand: they are produced by `db:migrate` (the `lib/tasks/annotate_rb.rake` hook runs `annotaterb models` after every migration) and configured in `.annotaterb.yml` via `:position*: after`. If an annotation looks stale or misplaced, regenerate it with `bundle exec annotaterb models` instead of editing the comment.

- Factories (`spec/factories/**`) must **never** carry a schema information block — a factory is test support code and does not need the table definition duplicated in it. This is enforced by `:exclude_factories: true` in `.annotaterb.yml`; do not add these comments to factories manually, and delete them if a merge or an older branch brings them back.

- Spec files (`spec/**/*_spec.rb`) must **never** carry a schema information block — a test class does not need the table definition. This is enforced by `:exclude_tests: true` in `.annotaterb.yml`; do not add these comments to specs manually.

- Every enum must be declared in the model with `validate: true` (or `validate: { allow_nil: true }` when the column is nullable) and have its values translated under the `enums.<model>.<column>` scope in the locale files, never rendered raw in a view.

## Code Style

- **NEVER use `# rubocop:disable` (or `# rubocop:todo`) comments to silence an offense.** A disable comment is not a fix — it hides a real problem and leaves the codebase inconsistent. When RuboCop reports an offense, rewrite the code so the cop passes. Examples of the expected fixes instead of a disable:
  - `Rails/StrongParametersExpect` → use `params.expect(...)` instead of `params.require(...).permit(...)`, with the double-array syntax for nested attributes: `params.expect(sale: [:customer_id, { sale_items_attributes: [%i[id owner_id _destroy]] }])`.
  - `Naming/PredicateMethod` / `Naming/PredicatePrefix` → rename the method or change what it returns (see the AASM guard pattern in the Controllers section) so it follows the Ruby convention.
  - `Rails/OutputSafety` → build the markup with `content_tag`/`safe_join`/`sanitize` instead of `html_safe`.
  - Metrics cops (`AbcSize`, `MethodLength`, `ClassLength`) → extract private methods, a form object, a helper, or a presenter.
  If a cop genuinely does not fit this project, the correct action is to configure it in `.rubocop.yml` (with the exclusion or option that expresses the rule), never to scatter inline disables across the code.

## Controllers

- Every controller of the app **must** inherit from `BaseController` (`app/controllers/base_controller.rb`), never from `ApplicationController` directly. `BaseController` inherits from `ApplicationController` and runs the `require_signed_in_user` `before_action`: a signed-in user goes on to the requested screen, and a visitor without a session is redirected to the login screen (`new_user_session_path`). The only controllers that keep inheriting from `ApplicationController` are the ones that must be reachable without a session — the Devise controllers (login), which already redirect a signed-in user to the home page, and `Admin::SessionsController`. A webhook called by another system (`Webhooks::EvolutionController`) has no user session: it lives under `Webhooks::`, inherits from `ActionController::API` and authenticates every request with a bearer token checked against the integration's account (the `webhook_token` of an `Evolution::Instance`), never one read from the credentials. Do not skip the authentication with `skip_before_action` to make a screen public without an explicit request.

Every `index` action that lists a collection **must** declare scopes with `has_scope`, apply them with `apply_scopes`, and paginate with `.page(params[:page])`. This is the standard pattern for all listing screens. Deviation from this only when explicitly requested.

```ruby
# Controller — declare scopes with has_scope, then apply + paginate in index
class FeaturesController < BaseController
  has_scope :by_name, as: :name

  def index
    authorize!(:read, Feature)

    @features = apply_scopes(current_tenant.features).page(params[:page])
  end
end
```

- Always chain `apply_scopes` before `.page()` so Kaminari paginates the already-filtered relation.
- For text searches with case-insensitive matching (ILIKE), always use Arel `matches` instead of raw SQL. Always wrap with `sanitize_sql_like` to prevent injection via LIKE wildcards.
- For models that have status-like fields used in select dropdowns, define a `self.statuses` class method that returns a hash mapping human-readable names (via I18n) to internal keys. This is the standard pattern for populating select fields in views.

- Do not `rescue` expected/known failure states (e.g. an AASM `InvalidTransition` because a record is already in the target state) directly in a controller action. Instead, add a guard method to the model (e.g. `validate_finish`, `validate_approve`) that checks the relevant AASM state predicate, adds an `errors.add(:base, ...)` and returns (bare `return`, no explicit boolean) when the action isn't allowed, or fires the event and returns its result otherwise. Never write `return true` / `return false` (or any branch that always returns a literal boolean) to make this pattern work — that trips `Naming/PredicateMethod` and only invites a `# rubocop:disable` you don't need; rely on the AASM event call's own truthy return and an implicit `nil` from the early `return` instead. The controller then branches on that value and reads `record.errors.full_messages.to_sentence` for the alert message, the same way form objects are handled — no `rescue` involved. Only use `rescue` in a controller action when explicitly requested, or for truly exceptional/unexpected errors (e.g. an external error class raised by a collaborator, like `Estimate::MissingCustomerError`) that don't fit the errors-on-the-model pattern.

  ```ruby
  # Model
  class Sale < ApplicationRecord
    def validate_finish(finished_by)
      if finished?
        errors.add(:base, :already_finished, message: I18n.t('sales.errors.already_finished'))
        return
      end

      finish!(finished_by)
    end
  end

  # Controller
  def finish
    authorize!(:finish_sale, :sale)

    if @sale.validate_finish(current_user)
      redirect_to sale_path(@sale), notice: t('.success')
    else
      redirect_to sale_path(@sale), alert: @sale.errors.full_messages.to_sentence
    end
  end
  ```

## PDFs

- The markup is compiled by `rust_typst_pdf`, a Rust binary that embeds Typst as a library and reads the markup from STDIN. It is **not** versioned: `bin/setup` compiles it into `bin/rust_typst_pdf` for development, and each Docker image compiles its own in the `typst-builder` stage. Never commit the binary — a macOS build cannot run in the Linux image. Templates are self-contained, so the compiler has no file system access: `#image(...)` and Typst packages are refused by design.

- PDF templates are `.pdf.erb` files that generate Typst markup. They follow the same I18n rules as HTML views — never use plain text directly; always use `t()` or `Model.human_attribute_name`.

- The PDF page header must **never** contain the raw label of the document (e.g., "Orçamento - River" is not acceptable as a standalone header label). Use a descriptive report title like `Relatório de Orçamento - River`.

- In PDF listing tables, only the **header row** should have a background color. Data rows must have no background fill. The correct Typst pattern is:
  ```
  fill: (col, row) => if row == 0 { rgb("#1a2a3a") } else { none },
  ```
  This rule applies to **all** PDF files in the project.

- Listing tables rendered by `shared/_pdf_table` never split a row across pages (`#set table.cell(breakable: false)`). Do not mix a `fr` column with `auto` columns in a wide table: Typst sizes the `auto` columns first and leaves the `fr` column almost no room, so its text overflows into the next column. Give every column an explicit width with `pdf_column` (see `freight_billing_pdf_columns`), pass `text_size:` to `PdfReport` when the table has many columns, and keep money and km values on one line with `TypstHelper::NO_BREAK_SPACE`.

- The `generated_at` footer line must follow the same format as `index.pdf.erb`: `Gerado em %{time}.` — without any engine or technology references (e.g., do **not** include "via Rust/Typst Engine" or similar).

- Never hardcode a currency symbol (e.g. `R$`) in a PDF template. Always format monetary values with the `typst_currency` helper (`app/helpers/application_helper.rb`), which wraps Rails' `number_to_currency` so the symbol/format follow the active I18n locale. Because Typst uses `$` to enter math mode, `typst_currency` escapes the symbol (`\$`) — never interpolate `number_to_currency` directly into a `.pdf.erb` template.

- All PDF templates (`.pdf.erb`) must be internationalized like any other view: never inline plain-text labels, always use `t()`/`Model.human_attribute_name`, and format numbers/currency/dates through locale-aware helpers rather than hardcoded formats.
