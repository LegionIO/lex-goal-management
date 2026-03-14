# frozen_string_literal: true

require 'legion/extensions/goal_management/version'
require 'legion/extensions/goal_management/helpers/constants'
require 'legion/extensions/goal_management/helpers/goal'
require 'legion/extensions/goal_management/helpers/goal_engine'
require 'legion/extensions/goal_management/runners/goal_management'

module Legion
  module Extensions
    module GoalManagement
      extend Legion::Extensions::Core if Legion::Extensions.const_defined? :Core
    end
  end
end
