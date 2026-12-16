module CompaniesHelper
  def company_edit_button
    return unless can?(:update, :company)

    link_to edit_company_path, class: 'btn btn-outline-secondary btn-round' do
      concat icon(:pencil, class: 'me-2')
      concat t('companies.show.edit')
    end
  end
end
