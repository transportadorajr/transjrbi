require 'rails_helper'

describe 'Admin resource groups', :admin do
  let!(:admin_user) { create(:admin_user) }

  context 'without a session' do
    let!(:resource_group) { create(:resource_group, name: 'Operação') }

    scenario 'redirects to the admin login screen' do
      visit admin_resource_groups_path

      expect(page).to have_current_path(admin_login_path)
    end

    scenario 'does not create a group' do
      expect do
        page.driver.submit :post, admin_resource_groups_path, { admin_resource_group: { name: 'Análises' } }
      end.not_to change(ResourceGroup, :count)

      expect(page).to have_current_path(admin_login_path)
    end

    scenario 'does not remove a group' do
      expect { page.driver.submit :delete, admin_resource_group_path(resource_group), {} }.not_to change(ResourceGroup, :count)

      expect(page).to have_current_path(admin_login_path)
    end
  end

  context 'with a signed in admin user' do
    before { sign_in_admin(admin_user) }

    context 'when there are no groups' do
      scenario 'shows the empty state message' do
        visit admin_resource_groups_path

        expect(ResourceGroup.count).to eq(0)
        expect(page).to have_text('Nenhum registro encontrado')
        expect(page).to have_no_table
      end
    end

    context 'when there are groups' do
      let!(:operation) { create(:resource_group, name: 'Operação') }
      let!(:analysis) { create(:resource_group, name: 'Análises') }
      let!(:freights) { create(:resource, name: 'Fretes', slug: 'freights', resource_group: operation) }
      let!(:trips) { create(:resource, name: 'Viagens', slug: 'trips', resource_group: operation) }

      scenario 'lists every group with the number of its resources' do
        within('#sidebar') { click_on 'Grupos de recursos' }

        expect(page).to have_current_path(admin_resource_groups_path)
        expect(ResourceGroup.count).to eq(2)
        expect(html_table_to_rows).to eq(
          [
            %w[Nome Recursos Ações],
            ['Análises', '0', 'Opções Alterar Excluir'],
            ['Operação', '2', 'Opções Alterar Excluir'],
          ],
        )
        expect(page).to have_text('2 registros')
        expect(page).to have_link('Novo Grupo', href: new_admin_resource_group_path)
      end

      scenario 'filters the groups by name' do
        visit admin_resource_groups_path
        fill_in 'Nome do grupo', with: 'opera'
        click_on 'Aplicar Filtros'

        expect(ResourceGroup.count).to eq(2)
        expect(html_table_to_rows).to eq(
          [
            %w[Nome Recursos Ações],
            ['Operação', '2', 'Opções Alterar Excluir'],
          ],
        )
      end
    end

    context 'when creating a group' do
      let!(:freights) { create(:resource, name: 'Fretes', slug: 'freights') }
      let!(:trips) { create(:resource, name: 'Viagens', slug: 'trips') }
      let!(:reports) { create(:resource, name: 'Relatórios', slug: 'reports') }

      scenario 'creates a group choosing its resources', :js do
        visit admin_resource_groups_path
        click_on 'Novo Grupo'

        expect(page).to have_current_path(new_admin_resource_group_path)

        fill_in 'Nome', with: 'Operação'

        within('#resource_ids_select') do
          find('.select2-trigger').click
          expect(all('.select2-option').map(&:text)).to eq(%w[Fretes Relatórios Viagens])

          find('.select2-search').fill_in(with: 'fre')
          find('.select2-option', text: 'Fretes').click
          find('.select2-search').fill_in(with: 'via')
          find('.select2-option', text: 'Viagens').click

          expect(all('.select2-tag__label').map(&:text)).to eq(%w[Fretes Viagens])
        end
        find('.form-card-title').click

        expect { click_on 'Cadastrar Grupo' }.to change(ResourceGroup, :count).by(1)

        expect(page).to have_current_path(admin_resource_groups_path)
        expect(page).to have_text('Grupo de recursos cadastrado com sucesso.')

        group = ResourceGroup.last
        expect(group.name).to eq('Operação')
        expect(group.resources).to contain_exactly(freights, trips)
        expect(reports.reload.resource_group).to be_nil
      end

      scenario 'shows the errors of the required fields' do
        visit new_admin_resource_group_path

        expect { click_on 'Cadastrar Grupo' }.not_to change(ResourceGroup, :count)

        expect(page).to have_text('Nome não pode ficar em branco')
      end

      context 'when the name is already taken' do
        let!(:existing_group) { create(:resource_group, name: 'Operação') }

        scenario 'shows the validation message' do
          visit new_admin_resource_group_path
          fill_in 'Nome', with: 'Operação'

          expect { click_on 'Cadastrar Grupo' }.not_to change(ResourceGroup, :count)

          expect(page).to have_text('Nome já está em uso por outro grupo')
        end
      end
    end

    context 'when editing a group' do
      let!(:operation) { create(:resource_group, name: 'Operação') }
      let!(:analysis) { create(:resource_group, name: 'Análises') }
      let!(:freights) { create(:resource, name: 'Fretes', slug: 'freights', resource_group: operation) }
      let!(:trips) { create(:resource, name: 'Viagens', slug: 'trips', resource_group: operation) }
      let!(:reports) { create(:resource, name: 'Relatórios', slug: 'reports', resource_group: analysis) }

      scenario 'removes a resource and moves another one from a different group', :js do
        visit admin_resource_groups_path
        within("#resource_group_#{operation.id} .inline-actions") { click_on 'Alterar' }

        expect(page).to have_current_path(edit_admin_resource_group_path(operation))
        expect(page).to have_field('Nome', with: 'Operação')

        fill_in 'Nome', with: 'Operação e frota'

        within('#resource_ids_select') do
          expect(all('.select2-tag__label').map(&:text)).to contain_exactly('Fretes', 'Viagens')

          find('.select2-tag', text: 'Viagens').find('.select2-tag__remove').click
          find('.select2-trigger').click
          find('.select2-option', text: 'Relatórios (em Análises)').click

          expect(all('.select2-tag__label').map(&:text)).to contain_exactly('Fretes', 'Relatórios (em Análises)')
        end
        find('.form-card-title').click

        expect { click_on 'Salvar Alterações' }.not_to change(ResourceGroup, :count)

        expect(page).to have_current_path(admin_resource_groups_path)
        expect(page).to have_text('Grupo de recursos atualizado com sucesso.')

        expect(operation.reload.name).to eq('Operação e frota')
        expect(operation.resources).to contain_exactly(freights, reports)
        expect(trips.reload.resource_group).to be_nil
        expect(analysis.resources.reload).to be_empty
      end

      scenario 'shows the errors when the name is removed' do
        visit edit_admin_resource_group_path(operation)
        fill_in 'Nome', with: ''
        click_on 'Salvar Alterações'

        expect(page).to have_text('Nome não pode ficar em branco')
        expect(operation.reload.name).to eq('Operação')
      end
    end

    context 'when removing a group' do
      let!(:operation) { create(:resource_group, name: 'Operação') }
      let!(:freights) { create(:resource, name: 'Fretes', slug: 'freights', resource_group: operation) }

      scenario 'removes the group and keeps its resources without a group' do
        visit admin_resource_groups_path

        expect(page).to have_css("#resource_group_#{operation.id} a[data-turbo-confirm='Tem certeza que deseja excluir este grupo? " \
                                 "Os recursos dele ficarão sem grupo.']")

        expect do
          page.driver.submit :delete, admin_resource_group_path(operation), {}
        end.to change(ResourceGroup, :count).by(-1).and not_change(Resource, :count)

        expect(page).to have_current_path(admin_resource_groups_path)
        expect(page).to have_text('Grupo de recursos excluído com sucesso.')
        expect(freights.reload.resource_group).to be_nil
      end
    end

    context 'when the group does not exist' do
      scenario 'renders the not found page' do
        visit edit_admin_resource_group_path(id: 0)

        expect(page.status_code).to eq(404)
      end
    end
  end

  context 'when the screen is opened on a phone', :js do
    let!(:operation) { create(:resource_group, name: 'Operação') }

    before { sign_in_admin(admin_user) }

    scenario 'collapses the actions into a menu without scrolling sideways' do
      visit admin_resource_groups_path
      use_mobile_screen

      within("#resource_group_#{operation.id}") do
        expect(page).to have_no_css('.inline-actions')
        click_button 'Opções'
        click_on 'Alterar'
      end

      expect(page).to have_current_path(edit_admin_resource_group_path(operation))
      expect(page.evaluate_script('document.documentElement.scrollWidth <= window.innerWidth')).to be(true)
    end
  end
end
