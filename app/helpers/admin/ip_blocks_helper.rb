module Admin
  module IpBlocksHelper
    STATUS_KINDS = { 'blocked' => :danger, 'expired' => :secondary, 'unblocked' => :success }.freeze

    def admin_ip_block_menu(ip_block)
      ip_block.blocked? ? [admin_ip_block_unblock_menu(ip_block)] : []
    end

    def admin_ip_block_status_badge(ip_block)
      status_badge(t(ip_block.status, scope: 'admin.ip_blocks.statuses'), kind: STATUS_KINDS.fetch(ip_block.status))
    end

    def admin_ip_block_unblocked_at(ip_block)
      ip_block.unblocked_at ? l(ip_block.unblocked_at, format: :short) : t('admin.ip_blocks.index.blank')
    end

    private

    def admin_ip_block_unblock_menu(ip_block)
      Menu.new(
        name: :unblock,
        record: ip_block,
        url: unblock_admin_ip_block_path(ip_block),
        icon: :unlock,
        color: :success,
        data: {
          turbo_confirm: t('admin.ip_blocks.index.confirm_unblock', ip_range: ip_block.ip_range_cidr),
          turbo_method: :patch,
        },
      )
    end
  end
end
