require 'rails_helper'

describe 'Cities' do
  let!(:tenant) { create(:tenant) }
  let!(:other_tenant) { create(:tenant, name: 'Outra Transportadora Ltda', trade_name: 'Outra') }
  let!(:resource) { create(:resource, name: 'Cidades', slug: 'cities') }

  context 'without a signed in user' do
    scenario 'redirects the listing to the login screen' do
      visit cities_path

      expect(page).to have_current_path(new_user_session_path)
    end

    scenario 'does not create a city' do
      expect do
        page.driver.submit :post, cities_path, { city: { name: 'Betim', state: 'MG' } }
      end.not_to change(City, :count)

      expect(page).to have_current_path(new_user_session_path)
    end
  end

  context 'when the owner is signed in' do
    let!(:owner) { create(:user, tenant:, name: 'Bruna Dona', user_type: :owner) }

    before { login_as(owner, scope: :user) }

    context 'when there are no cities' do
      scenario 'shows the empty state message' do
        visit cities_path

        expect(City.count).to eq(0)
        expect(page).to have_text('Nenhum registro encontrado')
        expect(page).to have_no_table
      end
    end

    context 'when there are cities' do
      let!(:vale_do_aco) { create(:macro_region, tenant:, city_names: %w[Ipatinga Timóteo]) }
      let!(:cubatao) { create(:city, tenant:, name: 'Cubatão', state: 'SP', base: true) }
      let!(:stranger_city) { create(:city, tenant: other_tenant, name: 'Cidade de Outra', state: 'MG') }

      scenario 'lists the cities of the tenant from the registrations menu' do
        visit root_path
        within('.sidebar-desktop') do
          click_on 'Cadastros'
          click_on 'Cidades'
        end

        expect(page).to have_current_path(cities_path)
        expect(City.count).to eq(4)
        expect(html_table_to_rows).to eq(
          [
            ['Nome', 'UF', 'Macro região', 'Base', 'Status', 'Ações'],
            ['Ipatinga', 'MG', 'VALE DO AÇO/MG', 'Fora da base', 'Ativa', 'Opções Visualizar Alterar Inativar Excluir'],
            ['Timóteo', 'MG', 'VALE DO AÇO/MG', 'Fora da base', 'Ativa', 'Opções Visualizar Alterar Inativar Excluir'],
            ['Cubatão', 'SP', 'Sem macro região', 'Base', 'Ativa', 'Opções Visualizar Alterar Inativar Excluir'],
          ],
        )
        expect(page).to have_link('Nova Cidade', href: new_city_path)
        expect(page).to have_no_text('Cidade de Outra')
      end

      scenario 'does not show the alert when every CT-e origin is in a macro region' do
        create(:atua_transport_document, tenant:, origin_city: 'IPATINGA', origin_state: 'MG', origin_macro_region: vale_do_aco)

        visit cities_path

        expect(page).to have_css('.page-title', text: 'Cidades')
        expect(page).to have_no_css('#unassigned_origins')
      end

      context 'when CT-e origins are in no macro region' do
        before do
          create_list(:atua_transport_document, 2, tenant:, origin_city: 'CASCAVEL', origin_state: 'PR')
          create(:atua_transport_document, tenant:, origin_city: 'MARINGA', origin_state: 'PR')
          create(:atua_transport_document, tenant: other_tenant, origin_city: 'TOLEDO', origin_state: 'PR')
        end

        scenario 'alerts the origin cities to be linked to a macro region' do
          visit cities_path

          within('#unassigned_origins') do
            expect(page).to have_text('2 cidades de origem de CT-e sem macro região')
            expect(page).to have_text('Vincule a cidade a uma macro região da UF para classificar os CT-es.')
            expect(all('li').map(&:text)).to eq(['CASCAVEL/PR 2 CT-es', 'MARINGA/PR 1 CT-e'])
            expect(page).to have_no_text('TOLEDO')
          end
        end
      end

      scenario 'filters the cities by name, state and macro region' do
        visit cities_path
        fill_in 'Nome da cidade', with: 'tim'
        fill_in 'UF', with: 'mg'
        select 'VALE DO AÇO/MG (MG)', from: 'Macro região'
        click_on 'Aplicar Filtros'

        expect(City.count).to eq(4)
        expect(html_table_to_rows).to eq(
          [
            ['Nome', 'UF', 'Macro região', 'Base', 'Status', 'Ações'],
            ['Timóteo', 'MG', 'VALE DO AÇO/MG', 'Fora da base', 'Ativa', 'Opções Visualizar Alterar Inativar Excluir'],
          ],
        )
      end

      scenario 'finds the city typed without its accents' do
        visit cities_path(name: 'cubatao')

        expect(City.count).to eq(4)
        expect(html_table_to_rows).to eq(
          [
            ['Nome', 'UF', 'Macro região', 'Base', 'Status', 'Ações'],
            ['Cubatão', 'SP', 'Sem macro região', 'Base', 'Ativa', 'Opções Visualizar Alterar Inativar Excluir'],
          ],
        )
      end

      scenario 'keeps the search when going back from a city' do
        visit cities_path(name: 'timoteo')
        click_on 'Timóteo'

        expect(page).to have_css('h1.page-title', text: 'Timóteo')

        click_on 'Voltar para cidades'

        expect(page).to have_current_path(cities_path(name: 'timoteo'))
        expect(City.count).to eq(4)
        expect(html_table_to_rows.drop(1).map(&:first)).to eq(['Timóteo'])
      end

      scenario 'filters the base cities' do
        visit cities_path
        select 'Base', from: 'Base'
        click_on 'Aplicar Filtros'

        expect(City.count).to eq(4)
        expect(html_table_to_rows).to eq(
          [
            ['Nome', 'UF', 'Macro região', 'Base', 'Status', 'Ações'],
            ['Cubatão', 'SP', 'Sem macro região', 'Base', 'Ativa', 'Opções Visualizar Alterar Inativar Excluir'],
          ],
        )
      end

      scenario 'filters the cities out of the bases' do
        visit cities_path(base: 'not_base')

        expect(City.count).to eq(4)
        expect(html_table_to_rows).to eq(
          [
            ['Nome', 'UF', 'Macro região', 'Base', 'Status', 'Ações'],
            ['Ipatinga', 'MG', 'VALE DO AÇO/MG', 'Fora da base', 'Ativa', 'Opções Visualizar Alterar Inativar Excluir'],
            ['Timóteo', 'MG', 'VALE DO AÇO/MG', 'Fora da base', 'Ativa', 'Opções Visualizar Alterar Inativar Excluir'],
          ],
        )
      end

      scenario 'filters the cities without a macro region' do
        visit cities_path
        select 'Sem macro região', from: 'Macro região'
        click_on 'Aplicar Filtros'

        expect(html_table_to_rows).to eq(
          [
            ['Nome', 'UF', 'Macro região', 'Base', 'Status', 'Ações'],
            ['Cubatão', 'SP', 'Sem macro região', 'Base', 'Ativa', 'Opções Visualizar Alterar Inativar Excluir'],
          ],
        )
      end

      scenario 'shows the city' do
        ipatinga = vale_do_aco.cities.find_by!(name: 'Ipatinga')

        visit cities_path
        click_on 'Ipatinga'

        expect(page).to have_current_path(city_path(ipatinga), ignore_query: true)
        expect(page).to have_css('h1.page-title', text: 'Ipatinga')
        expect(dl_to_hash('#city_data')).to eq(
          'Nome' => ipatinga.name,
          'UF' => ipatinga.state,
          'Macro região' => ipatinga.macro_region.name,
          'Base' => 'Fora da base',
        )
      end

      scenario 'shows a base city' do
        visit city_path(cubatao)

        expect(dl_to_hash('#city_data')).to eq(
          'Nome' => cubatao.name, 'UF' => cubatao.state, 'Macro região' => 'Sem macro região', 'Base' => 'Base',
        )
      end

      scenario 'does not show a city of another tenant' do
        visit city_path(stranger_city)

        expect(page.status_code).to eq(404)
      end
    end

    context 'when changing the status of a city' do
      let!(:active_city) { create(:city, tenant:, name: 'Ipatinga') }
      let!(:inactive_city) { create(:city, tenant:, name: 'Timóteo', activated_at: nil) }
      let!(:stranger_city) { create(:city, tenant: other_tenant, name: 'Cidade de Outra') }

      scenario 'offers the toggle that matches the status of each city' do
        visit cities_path

        expect(page).to have_link('Inativar', href: deactivate_city_path(active_city))
        expect(page).to have_link('Ativar', href: activate_city_path(inactive_city))
      end

      scenario 'filters the citys by status' do
        visit cities_path(status: 'deactivated')

        expect(page).to have_css("#city_#{inactive_city.id}")
        expect(page).to have_no_css("#city_#{active_city.id}")
      end

      scenario 'deactivates an active city from the listing' do
        visit cities_path

        expect { page.driver.submit :patch, deactivate_city_path(active_city), {} }.not_to change(City, :count)

        expect(page).to have_current_path(cities_path)
        expect(page).to have_text('Registro inativado com sucesso.')
        expect(active_city.reload).not_to be_activated
      end

      scenario 'activates an inactive city from the listing' do
        visit cities_path

        expect { page.driver.submit :patch, activate_city_path(inactive_city), {} }.not_to change(City, :count)

        expect(page).to have_current_path(cities_path)
        expect(page).to have_text('Registro ativado com sucesso.')
        expect(inactive_city.reload).to be_activated
      end

      scenario 'does not change the status of a city of another tenant' do
        page.driver.submit :patch, deactivate_city_path(stranger_city), {}

        expect(page.status_code).to eq(404)
        expect(stranger_city.reload).to be_activated
      end
    end

    context 'when creating a city' do
      let!(:vale_do_aco) { create(:macro_region, tenant:) }
      let!(:interior) { create(:macro_region, :interior_sp, tenant:) }
      let!(:belo_oriente_document) { create(:atua_transport_document, tenant:, origin_city: 'BELO ORIENTE', origin_state: 'MG') }

      scenario 'creates a city in a macro region and assigns the documents of the city' do
        visit cities_path
        click_on 'Nova Cidade'

        expect(page).to have_select('Macro região', options: ['Resto do estado', 'VALE DO AÇO/MG (MG)'])

        fill_in 'Nome', with: 'Belo Oriente'
        fill_in 'UF', with: 'mg'
        select 'VALE DO AÇO/MG (MG)', from: 'Macro região'
        check 'Base'

        expect { click_on 'Cadastrar Cidade' }.to change(City, :count).by(1)

        city = City.last
        expect(page).to have_current_path(city_path(city))
        expect(page).to have_text('Cidade cadastrada com sucesso.')
        expect(city).to have_attributes(tenant:, name: 'Belo Oriente', state: 'MG', macro_region: vale_do_aco)
        expect(city).to be_base
        expect(belo_oriente_document.reload.origin_macro_region).to eq(vale_do_aco)
      end

      scenario 'shows the errors of the form' do
        visit new_city_path
        fill_in 'Nome', with: 'TIMOTEO'
        fill_in 'UF', with: 'MG'

        expect { click_on 'Cadastrar Cidade' }.not_to change(City, :count)

        expect(page).to have_text('Nome já está cadastrada nesta UF')
      end

      scenario 'rejects a macro region of another state' do
        visit new_city_path
        fill_in 'Nome', with: 'Cubatão'
        fill_in 'UF', with: 'SP'
        select 'VALE DO AÇO/MG (MG)', from: 'Macro região'

        expect { click_on 'Cadastrar Cidade' }.not_to change(City, :count)

        expect(page).to have_text('Macro região é de outra UF (MG)')
      end
    end

    context 'when editing a city' do
      let!(:vale_do_aco) { create(:macro_region, tenant:) }
      let!(:ipatinga) { vale_do_aco.cities.find_by!(name: 'Ipatinga') }
      let!(:ipatinga_document) { create(:atua_transport_document, tenant:, origin_city: 'IPATINGA', origin_state: 'MG') }

      before { MacroRegions::AssignCommand.call(tenant) }

      scenario 'takes the city out of its macro region and moves its documents to the rest of the state' do
        visit cities_path
        within("#city_#{ipatinga.id} .inline-actions") { click_on 'Alterar' }

        expect(page).to have_current_path(edit_city_path(ipatinga), ignore_query: true)
        expect(page).to have_field('Nome', with: 'Ipatinga')
        expect(page).to have_select('Macro região', selected: 'VALE DO AÇO/MG (MG)')
        expect(page).to have_unchecked_field('Base')

        select 'Resto do estado', from: 'Macro região'
        check 'Base'

        expect { click_on 'Salvar Alterações' }.to change(MacroRegion, :count).by(1)

        remaining_region = MacroRegion.last
        expect(page).to have_current_path(city_path(ipatinga), ignore_query: true)
        expect(page).to have_text('Cidade atualizada com sucesso.')
        expect(dl_to_hash).to include('Macro região' => 'RESTO DE MINAS GERAIS', 'Base' => 'Base')
        expect(remaining_region).to have_attributes(name: 'RESTO DE MINAS GERAIS', state: 'MG', remaining_state: true)
        expect(ipatinga.reload).to have_attributes(name: 'Ipatinga', state: 'MG', macro_region: remaining_region)
        expect(ipatinga_document.reload.origin_macro_region).to eq(remaining_region)
        expect(ipatinga).to be_base
      end
    end

    context 'when editing a base city' do
      let!(:betim) { create(:city, tenant:, name: 'Betim', base: true) }

      scenario 'keeps the date the city became a base and removes the flag when unchecked' do
        base_at = betim.base_at

        visit edit_city_path(betim)
        expect { click_on 'Salvar Alterações' }.not_to change(City, :count)

        expect(betim.reload.base_at).to eq(base_at)

        visit edit_city_path(betim)
        uncheck 'Base'
        expect { click_on 'Salvar Alterações' }.not_to change(City, :count)

        expect(page).to have_text('Cidade atualizada com sucesso.')
        expect(betim.reload).not_to be_base
      end
    end

    context 'when removing a city' do
      let!(:vale_do_aco) { create(:macro_region, tenant:) }
      let!(:ipatinga) { vale_do_aco.cities.find_by!(name: 'Ipatinga') }
      let!(:ipatinga_document) { create(:atua_transport_document, tenant:, origin_city: 'IPATINGA', origin_state: 'MG') }

      before { MacroRegions::AssignCommand.call(tenant) }

      scenario 'removes the city and moves its documents out of the region' do
        visit cities_path

        expect(page).to have_css(
          "#city_#{ipatinga.id} a[data-turbo-confirm='Tem certeza que deseja excluir esta cidade? " \
          "Os CT-es dela passam para outra macro região da UF ou para Outras Regiões.']",
        )

        expect { page.driver.submit :delete, city_path(ipatinga), {} }.to change(City, :count).by(-1)

        expect(page).to have_current_path(cities_path)
        expect(page).to have_text('Cidade excluída com sucesso.')
        expect(ipatinga_document.reload.origin_macro_region).to be_nil
      end
    end
  end

  context 'when an operator is signed in' do
    let!(:operator) { create(:user, tenant:, name: 'Carla Operadora') }
    let!(:city) { create(:city, tenant:) }

    before { login_as(operator, scope: :user) }

    context 'without access to the cities' do
      scenario 'is sent back with an access denied message' do
        visit cities_path

        expect(page).to have_current_path(root_path)
        expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
      end
    end

    context 'with read access to the cities' do
      let!(:access) { create(:access, user: operator, resource:, reads: true) }

      scenario 'lists the cities without the management actions' do
        visit cities_path

        expect(City.count).to eq(1)
        expect(html_table_to_rows).to eq(
          [
            ['Nome', 'UF', 'Macro região', 'Base', 'Status', 'Ações'],
            ['Ipatinga', 'MG', 'Sem macro região', 'Fora da base', 'Ativa', ''],
          ],
        )
        expect(page).to have_no_link('Nova Cidade')

        click_on 'Ipatinga'

        expect(page).to have_no_link('Alterar', exact: true)
      end

      scenario 'cannot change a city through a forged request' do
        page.driver.submit :patch, city_path(city), { city: { name: 'Outra' } }

        expect(page).to have_text('Você não possui acesso a esta funcionalidade.')
        expect(city.reload.name).to eq('Ipatinga')
      end
    end
  end

  context 'when the screen is opened on a phone', :js do
    let!(:owner) { create(:user, tenant:, user_type: :owner) }
    let!(:city) { create(:city, tenant:) }

    before { login_as(owner, scope: :user) }

    scenario 'keeps the essential columns and collapses the actions into a menu' do
      visit cities_path
      use_mobile_screen

      expect(page).to have_css('th', text: 'NOME')
      expect(page).to have_no_css('th', text: 'MACRO REGIÃO')
      expect(page).to have_no_css('th', text: 'BASE')

      within("#city_#{city.id}") do
        expect(page).to have_no_css('.inline-actions')
        click_button 'Opções'
        click_on 'Alterar'
      end

      expect(page).to have_current_path(edit_city_path(city), ignore_query: true)
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
    end
  end
end
