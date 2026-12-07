module Admin
  class IpBlocksController < BaseController
    has_scope :by_ip, as: :ip
    has_scope :by_status, as: :status

    def index
      @ip_blocks = apply_sort(apply_scopes(IpBlock.all), updated_at: :desc, id: :desc).page(params[:page])
      @total_count = IpBlock.count
      @active_count = IpBlock.active.count
      @inactive_count = IpBlock.inactive.count
    end

    def unblock
      @ip_block = IpBlock.find(params.expect(:id))

      if @ip_block.validate_unblock
        redirect_to admin_ip_blocks_path, notice: t('.success', ip_range: @ip_block.ip_range_cidr)
      else
        redirect_to admin_ip_blocks_path, alert: @ip_block.errors.full_messages.to_sentence
      end
    end
  end
end
