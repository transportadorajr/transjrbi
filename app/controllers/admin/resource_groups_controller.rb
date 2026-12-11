module Admin
  class ResourceGroupsController < BaseController
    has_scope :by_name, as: :name

    before_action :set_resource_group, only: %i[edit update destroy]

    def index
      @resource_groups = apply_sort(apply_scopes(ResourceGroup.preload(:resources)), :name, :id).page(params[:page])
    end

    def new
      @resource_group_form = Admin::ResourceGroupForm.new
    end

    def edit
      @resource_group_form = Admin::ResourceGroupForm.for_resource_group(@resource_group)
    end

    def create
      @resource_group_form = Admin::ResourceGroupForm.new(resource_group_params)

      if @resource_group_form.save
        redirect_to admin_resource_groups_path, notice: t('.success')
      else
        flash.now[:alert] = @resource_group_form.errors.full_messages.to_sentence
        render :new, status: :unprocessable_content
      end
    end

    def update
      @resource_group_form = Admin::ResourceGroupForm.for_resource_group(@resource_group)
      @resource_group_form.assign_attributes(resource_group_params)

      if @resource_group_form.save
        redirect_to admin_resource_groups_path, notice: t('.success')
      else
        flash.now[:alert] = @resource_group_form.errors.full_messages.to_sentence
        render :edit, status: :unprocessable_content
      end
    end

    def destroy
      @resource_group.destroy!

      redirect_to admin_resource_groups_path, notice: t('.success')
    end

    private

    def set_resource_group
      @resource_group = ResourceGroup.find(params.expect(:id))
    end

    def resource_group_params
      params.expect(admin_resource_group: [:name, { resource_ids: [] }])
    end
  end
end
