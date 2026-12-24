module RSpec::Rails
  RSpec.describe FileFixtureSupport, :with_isolated_config do
    let(:root_path) { File.expand_path('../../../', __dir__) }

    def expand(path)
      File.expand_path(path, root_path)
    end

    def group_including_file_fixture_support
      RSpec::Core::ExampleGroup.describe do
        include FileFixtureSupport
      end
    end

    it "expands a relative configured file_fixture_path against the working directory" do
      path = 'spec/fixtures/files'

      RSpec.configuration.file_fixture_path = path

      expect(group_including_file_fixture_support.file_fixture_path).to eq(expand(path))
    end

    it "will not expand an already absolute path" do
      path = '/path/to/fixtures'

      RSpec.configuration.file_fixture_path = path

      expect(group_including_file_fixture_support.file_fixture_path).to eq(path)
    end

    it 'will expand a relative pathname' do
      pathname = Pathname.new('path/to/fixtures')

      RSpec.configuration.file_fixture_path = pathname

      expect(group_including_file_fixture_support.file_fixture_path).to eq Pathname.new(expand(pathname))
    end

    it 'will not alter an absolute pathname' do
      pathname = Pathname.new('/path/to/fixtures')

      RSpec.configuration.file_fixture_path = pathname

      expect(group_including_file_fixture_support.file_fixture_path).to eq pathname
    end

    it "does not expand against Rails.root, which is the dummy app in engines" do
      root_path = Pathname.new('/path/to/engine/spec/dummy')

      allow(::Rails).to receive(:root).and_return(root_path)

      RSpec.configuration.file_fixture_path = 'spec/fixtures/files'

      expect(group_including_file_fixture_support.file_fixture_path).to_not include root_path
    end

    if defined?(ActiveStorage::FixtureSet)
      context "with ActiveStorage" do
        let(:expanded_path) { expand('spec/fixtures/files') }

        around do |example|
          original_path = ActiveStorage::FixtureSet.file_fixture_path
          begin
            RSpec.configuration.file_fixture_path = 'spec/fixtures/files'

            example.run
          ensure
            ActiveStorage::FixtureSet.file_fixture_path = original_path
          end
        end

        it "applies the expanded path to ActiveStorage::FixtureSet" do
          group_including_file_fixture_support

          expect(ActiveStorage::FixtureSet.file_fixture_path).to eq(expanded_path)
        end
      end
    end

    context "without ActiveStorage" do
      before { hide_const('ActiveStorage::FixtureSet') }

      it "still applies the expanded path to the example group" do
        RSpec.configuration.file_fixture_path = 'spec/fixtures/files'

        expanded_path = File.join(Dir.pwd, 'spec/fixtures/files')

        expect(group_including_file_fixture_support.file_fixture_path).to eq(expanded_path)
      end
    end
  end
end
