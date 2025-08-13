# frozen_string_literal: true

require "cmd/shared_examples/args_parse"
require "cmd/upgrade"

RSpec.describe Homebrew::Cmd::UpgradeCmd do
  include FileUtils
  it_behaves_like "parseable arguments"

  it "upgrades a Formula and cleans up old versions", :integration_test do
    setup_test_formula "testball"
    (HOMEBREW_CELLAR/"testball/0.0.1/foo").mkpath

    expect { brew "upgrade" }.to be_a_success

    expect(HOMEBREW_CELLAR/"testball/0.1").to be_a_directory
    expect(HOMEBREW_CELLAR/"testball/0.0.1").not_to exist
  end

  it "upgrades with asking for user prompts", :integration_test do
    setup_test_formula "testball"
    (HOMEBREW_CELLAR/"testball/0.0.1/foo").mkpath

    expect do
      brew "upgrade", "--ask"
    end.to output(/.*Formula\s*\(1\):\s*testball.*/).to_stdout.and not_to_output.to_stderr

    expect(HOMEBREW_CELLAR/"testball/0.1").to be_a_directory
    expect(HOMEBREW_CELLAR/"testball/0.0.1").not_to exist
  end

  it "refuses to upgrades a forbidden formula", :integration_test do
    setup_test_formula "testball"
    (HOMEBREW_CELLAR/"testball/0.0.1/foo").mkpath

    expect { brew "upgrade", "testball", { "HOMEBREW_FORBIDDEN_FORMULAE" => "testball" } }
      .to not_to_output(%r{#{HOMEBREW_CELLAR}/testball/0\.1}o).to_stdout
      .and output(/testball was forbidden/).to_stderr
      .and be_a_failure
    expect(HOMEBREW_CELLAR/"testball/0.1").not_to exist
  end

  it "links newer version when upgrade was interrupted", :integration_test do
    setup_test_formula "testball"

    # Install the formula normally first
    brew "install", "testball"

    # Create an older version directory to simulate previous install
    old_version_dir = HOMEBREW_CELLAR/"testball/0.0.1"
    old_version_dir.mkpath
    (old_version_dir/"bin").mkpath

    # Unlink current version to simulate interrupted state
    Formula["testball"].linked_keg.unlink

    # Link the older version instead
    Keg.new(old_version_dir).link

    # Now testball 0.1 is installed but 0.0.1 is linked (interrupted upgrade scenario)
    expect(Formula["testball"].installed_kegs).to be_any { |k| k.version.to_s == "0.1" }
    expect(Formula["testball"].linked_version.to_s).to eq("0.0.1")

    # Check that Formula#outdated? now detects this case
    expect(Formula["testball"]).to be_outdated

    # Run upgrade - it should detect and fix the situation
    expect { brew "upgrade" }.to be_a_success

    # Verify the newer version is now linked
    expect(Formula["testball"].linked_version.to_s).to eq("0.1")
  end
end
