module Atua
  module EmptyLegDisregardable
    extend ActiveSupport::Concern

    included do
      belongs_to :empty_leg_disregarded_by, class_name: '::User', optional: true, inverse_of: false

      time_based_flag :empty_leg_disregarded, scheduled: false
    end

    def validate_disregard_empty_leg(user)
      if empty_leg_disregarded?
        errors.add(:base, :empty_leg_already_disregarded)
        return
      end

      ::EmptyLegs::DisregardCommand.call(self, user)
    end

    def validate_regard_empty_leg
      unless empty_leg_disregarded?
        errors.add(:base, :empty_leg_already_regarded)
        return
      end

      ::EmptyLegs::RegardCommand.call(self)
    end
  end
end
