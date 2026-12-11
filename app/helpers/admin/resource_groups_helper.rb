module Admin
  module ResourceGroupsHelper
    def admin_resource_group_menu(resource_group)
      [admin_resource_group_edit_menu(resource_group), admin_resource_group_destroy_menu(resource_group)]
    end

    def admin_resource_group_form_url(resource_group_form)
      resource_group_form.persisted? ? admin_resource_group_path(resource_group_form.resource_group) : admin_resource_groups_path
    end

    def admin_resource_group_form_submit_label(resource_group_form)
      t("helpers.submit.admin_resource_group.#{resource_group_form.persisted? ? :update : :create}")
    end

    def admin_resource_group_resource_options(resource_group_form)
      resource_group_form.available_resources.preload(:resource_group).map do |resource|
        [admin_resource_group_resource_label(resource, resource_group_form), resource.id]
      end
    end

    private

    def admin_resource_group_resource_label(resource, resource_group_form)
      group = resource.resource_group
      return resource.translated_name if group.nil? || group.id == resource_group_form.id

      t('admin.resource_groups.form.resource_in_group', resource: resource.translated_name, group: group.name)
    end

    def admin_resource_group_edit_menu(resource_group)
      Menu.new(name: :edit, record: resource_group, url: edit_admin_resource_group_path(resource_group), icon: :pencil)
    end

    def admin_resource_group_destroy_menu(resource_group)
      Menu.new(
        name: :destroy,
        record: resource_group,
        url: admin_resource_group_path(resource_group),
        icon: :'x-circle',
        data: {
          turbo_confirm: t('admin.resource_groups.index.confirm_destroy'),
          turbo_method: :delete,
        },
      )
    end
  end
end
