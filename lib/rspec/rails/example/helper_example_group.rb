require 'rspec/rails/view_assigns'

module RSpec
  module Rails
    # @api public
    # Container module for helper specs.
    module HelperExampleGroup
      extend ActiveSupport::Concern
      include RSpec::Rails::ViewAssigns

      # @private
      def self.append_features(base)
        # `Behavior` calls `setup` when it is included, so add `setup` first.
        base.include RSpec::Rails::RailsExampleGroup

        # Loading `ActionView::TestCase` defines a controller, which by default
        # loads every helper in the app. Wait until a helper spec needs it.
        base.include ActionView::TestCase::Behavior
        super
      end

      # Class-level DSL for helper specs.
      module ClassMethods
        # Specifies the routeset that will be used for the example group. This
        # is most useful when testing Rails engines.
        #
        # @example
        #     describe MyEngine::WidgetsHelper do
        #       routes { MyEngine::Engine.routes }
        #
        #       # ...
        #     end
        def routes
          before do
            self.routes = yield
          end
        end

        private

        def determine_constant_from_test_name(_ignore)
          described_class if yield(described_class)
        end
      end

      # @!attribute [r]
      # Returns the Rails routes used for the spec.
      attr_reader :routes

      # Returns an instance of ActionView::Base with the helper being specified
      # mixed in, along with any of the built-in rails helpers.
      def helper
        _view.tap do |v|
          v.extend(ApplicationHelper) if defined?(ApplicationHelper)
          v.assign(view_assigns)
        end
      end

    private

      # RSpec Rails uses this to make Rails routes easily available to specs.
      def routes=(routes)
        @routes = routes
        controller.class.include(routes.url_helpers)
      end

      def _controller_path(example)
        example.example_group.described_class.to_s.sub(/Helper/, '').underscore
      end

      included do
        before do |example|
          controller.controller_path = _controller_path(example)
        end
      end
    end
  end
end
