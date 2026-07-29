# frozen_string_literal: true

require "bundler/gem_tasks"
require "fileutils"
require "open3"
require "rbconfig"
require "rspec/core/rake_task"
require "shellwords"

RSpec::Core::RakeTask.new(:spec)

namespace :fixtures do
  desc "Generate deterministic OBJ, STL, and PLY fixtures"
  task :generate do
    require_relative "spec/support/fixture_builder"
    FixtureBuilder.generate
  end

  desc "Fail if generated fixtures are stale"
  task :check do
    require_relative "spec/support/fixture_builder"
    stale = FixtureBuilder.stale
    abort "generated fixtures are stale: #{stale.join(", ")}" unless stale.empty?
  end
end

namespace :generator do
  desc "Regenerate Assimp FFI declarations and the native layout probe"
  task :generate do
    sh(RbConfig.ruby, File.join(__dir__, "generator", "generate.rb"))
  end

  desc "Fail if generated FFI declarations are stale"
  task :check do
    sh(RbConfig.ruby, File.join(__dir__, "generator", "generate.rb"), "--check")
  end
end

namespace :native do
  desc "Verify every generated FFI struct against the C compiler"
  task verify_layout: "generator:check" do
    include_dir = ENV.fetch("ASSIMP_INCLUDE_DIR")
    config_include_dir = ENV.fetch("ASSIMP_CONFIG_INCLUDE_DIR", include_dir)
    directory = File.join(__dir__, "tmp", "layout")
    FileUtils.mkdir_p(directory)
    executable = File.join(directory, "layout_probe#{RbConfig::CONFIG.fetch("EXEEXT")}")
    compiler = Shellwords.split(ENV.fetch("CC", RbConfig::CONFIG.fetch("CC")))
    sh(
      *compiler,
      "-std=c11",
      "-I#{config_include_dir}",
      "-I#{include_dir}",
      File.join(__dir__, "generator", "layout_probe.c"),
      "-o", executable
    )
    output, status = Open3.capture2e(executable)
    raise "layout probe failed:\n#{output}" unless status.success?

    output_path = File.join(directory, "layouts.tsv")
    File.binwrite(output_path, output)
    sh(RbConfig.ruby, File.join(__dir__, "generator", "verify_layout.rb"), output_path)
  end
end

task spec: "fixtures:check"
task default: :spec
