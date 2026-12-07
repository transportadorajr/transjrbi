module Admin
  class IpBlock < ApplicationRecord
    include Sortable

    REQUESTS_LIMIT = 50
    PERIOD = 1.second
    BLOCK_DURATION = 1.hour
    RETENTION = 30.days
    IPV4_PREFIX = 24
    IPV6_PREFIX = 64
    CACHE_TTL = 30.seconds
    CACHE = ActiveSupport::Cache::MemoryStore.new
    STATUSES = %w[blocked expired unblocked].freeze

    time_based_flag :unblocked, scheduled: false

    sortable :ip_range, -> { arel_table[:ip_range] }
    sortable :requests_count, -> { arel_table[:requests_count] }
    sortable :blocked_until, -> { arel_table[:blocked_until] }

    validates :ip_range, :last_ip, :blocked_until, presence: true

    scope :active, -> { not_unblocked.where(blocked_until: Time.current..) }
    scope :inactive, -> { unblocked.or(where(blocked_until: ...Time.current)) }
    scope :expired, -> { where(blocked_until: ...RETENTION.ago) }
    scope :covering, ->(ip) { where('admin_ip_blocks.ip_range >>= ?::inet', ip.to_s) }
    scope :by_ip, ->(ip) { parse_ip(ip) ? covering(ip) : none }
    scope :by_status, ->(status) {
      case status
      when 'blocked' then active
      when 'expired' then not_unblocked.where(blocked_until: ...Time.current)
      when 'unblocked' then unblocked
      else all
      end
    }

    class << self
      def range_for(ip)
        address = IPAddr.new(ip.to_s)
        address.mask(address.ipv4? ? IPV4_PREFIX : IPV6_PREFIX)
      end

      def blocked_ip?(ip)
        address = parse_ip(ip)
        return false unless address

        active_ranges.any? { |range| range.family == address.family && range.include?(address) }
      end

      def parse_ip(ip)
        IPAddr.new(ip.to_s)
      rescue IPAddr::InvalidAddressError
        nil
      end

      def reset_cache
        CACHE.clear
      end

      def statuses
        STATUSES.index_by { |status| I18n.t(status, scope: 'admin.ip_blocks.statuses') }
      end

      private

      def active_ranges
        CACHE.fetch(:active_ranges, expires_in: CACHE_TTL) { active.pluck(:ip_range) }
      end
    end

    def blocked?
      !unblocked? && blocked_until.future?
    end

    def status
      return 'unblocked' if unblocked?

      blocked? ? 'blocked' : 'expired'
    end

    def ip_range_cidr
      "#{ip_range}/#{ip_range.prefix}"
    end

    def validate_unblock
      unless blocked?
        errors.add(:base, :not_blocked, message: I18n.t('admin.ip_blocks.errors.not_blocked'))
        return
      end

      update(unblocked: true).tap { self.class.reset_cache }
    end
  end
end

# == Schema Information
#
# Table name: admin_ip_blocks
#
#  id             :bigint           not null, primary key
#  blocked_until  :datetime         not null
#  blocks_count   :integer          default(1), not null
#  ip_range       :cidr             not null
#  last_ip        :inet             not null
#  requests_count :integer          default(0), not null
#  unblocked_at   :datetime
#  created_at     :datetime         not null
#  updated_at     :datetime         not null
#
# Indexes
#
#  index_admin_ip_blocks_on_blocked_until  (blocked_until)
#  index_admin_ip_blocks_on_ip_range       (ip_range) UNIQUE
#
