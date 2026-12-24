require 'active_support/testing/file_fixtures'

module RSpec
  module Rails
    # @private
    module FileFixtureSupport
      extend ActiveSupport::Concern
      include ActiveSupport::Testing::FileFixtures

      included do
        fixture_path_to_set =
          case RSpec.configuration.file_fixture_path
          when Pathname
            if RSpec.configuration.file_fixture_path.absolute?
              RSpec.configuration.file_fixture_path
            else
              Pathname.new(File.expand_path(RSpec.configuration.file_fixture_path))
            end
          when String
            File.expand_path(RSpec.configuration.file_fixture_path)
          else
            RSpec.configuration.file_fixture_path
          end

        self.file_fixture_path = fixture_path_to_set
        if defined?(ActiveStorage::FixtureSet)
          ActiveStorage::FixtureSet.file_fixture_path = fixture_path_to_set
        end
      end
    end
  end
end
