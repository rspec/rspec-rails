module RSpec::Rails
  RSpec.describe FileFixtureSupport, :with_isolated_config do
    let(:expanded_path) { File.join(Dir.pwd, 'spec/fixtures/files') }

    before { RSpec.configuration.file_fixture_path = 'spec/fixtures/files' }

    def group_including_file_fixture_support
      RSpec::Core::ExampleGroup.describe do
        include FileFixtureSupport
      end
    end

    it "expands a relative configured file_fixture_path against the working directory" do
      expect(group_including_file_fixture_support.file_fixture_path).to eq(expanded_path)
    end

    it "does not expand against Rails.root, which is the dummy app in engines" do
      allow(::Rails).to receive(:root).and_return(Pathname.new('/path/to/engine/spec/dummy'))

      expect(group_including_file_fixture_support.file_fixture_path).to eq(expanded_path)
    end

    if defined?(ActiveStorage::FixtureSet)
      context "with ActiveStorage" do
        around do |example|
          original_path = ActiveStorage::FixtureSet.file_fixture_path
          begin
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
        expect(group_including_file_fixture_support.file_fixture_path).to eq(expanded_path)
      end
    end
  end
end
