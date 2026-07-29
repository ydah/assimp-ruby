# frozen_string_literal: true

require "bundler"
require "fileutils"
require "rbconfig"
require_relative "../lib/assimp/native/platform"
require_relative "../lib/assimp/version"

module AssimpNativePackage
  extend Rake::FileUtilsExt
  module_function

  ROOT = File.expand_path("..", __dir__)
  ASSIMP_VERSION = "5.4.3"
  PLATFORM = Assimp::Native::Platform.tag
  SOURCE_DIR = File.expand_path(
    ENV.fetch("ASSIMP_SOURCE_DIR", File.join(ROOT, "tmp", "assimp-#{ASSIMP_VERSION}"))
  )
  BUILD_DIR = File.join(ROOT, "tmp", "native", PLATFORM)

  def explicit_library
    value = ENV["ASSIMP_LIBRARY_PATH"]
    return if value.nil? || value.empty?

    path = File.expand_path(value)
    raise "ASSIMP_LIBRARY_PATH does not point to a file: #{path}" unless File.file?(path)

    path
  end

  def fetch_source
    return if File.file?(File.join(SOURCE_DIR, "CMakeLists.txt"))
    raise "#{SOURCE_DIR} exists but is not an Assimp source tree" if File.exist?(SOURCE_DIR)

    FileUtils.mkdir_p(File.dirname(SOURCE_DIR))
    sh(
      "git", "clone", "--depth", "1", "--branch", "v#{ASSIMP_VERSION}",
      "https://github.com/assimp/assimp.git", SOURCE_DIR
    )
  end

  def configure
    fetch_source
    host_os = RbConfig::CONFIG.fetch("host_os")
    bundled_zlib = host_os.match?(/mswin|mingw/) ? "ON" : "OFF"
    command = [
      "cmake",
      "-S", SOURCE_DIR,
      "-B", BUILD_DIR,
      "-DCMAKE_BUILD_TYPE=Release",
      "-DBUILD_SHARED_LIBS=ON",
      "-DASSIMP_BUILD_ASSIMP_TOOLS=OFF",
      "-DASSIMP_BUILD_SAMPLES=OFF",
      "-DASSIMP_BUILD_TESTS=OFF",
      "-DASSIMP_BUILD_DOCS=OFF",
      "-DASSIMP_BUILD_DRACO=OFF",
      "-DASSIMP_BUILD_ZLIB=#{bundled_zlib}",
      "-DASSIMP_WARNINGS_AS_ERRORS=OFF",
      "-DASSIMP_INJECT_DEBUG_POSTFIX=OFF",
      "-DASSIMP_IGNORE_GIT_HASH=ON",
      "-DASSIMP_NO_EXPORT=ON"
    ]
    command << "-DUSE_STATIC_CRT=ON" if host_os.match?(/mswin|mingw/)
    if host_os.include?("darwin")
      command << "-DCMAKE_OSX_ARCHITECTURES=#{RbConfig::CONFIG.fetch("host_cpu")}"
    end
    sh(*command)
  end

  def compile
    configure
    sh("cmake", "--build", BUILD_DIR, "--config", "Release", "--parallel")
  end

  def built_library
    names = Assimp::Native::Platform.library_names
    files = Dir.glob(File.join(BUILD_DIR, "**", "*")).select { |path| File.file?(path) }
    match = names.lazy.filter_map do |name|
      files.find { |path| File.basename(path) == name }
    end.first
    match ||= files.find do |path|
      basename = File.basename(path)
      basename.match?(/\Alibassimp(?:\.\d+(?:\.\d+)*)?\.(?:so|dylib)\z/) ||
        basename.match?(/\Aassimp-vc\d+-mt\.dll\z/)
    end
    raise "Assimp shared library was not found in #{BUILD_DIR}" unless match

    File.realpath(match)
  end

  def stage
    source = explicit_library
    unless source
      compile
      source = built_library
    end

    destination = File.join(ROOT, "lib", "assimp", "native", PLATFORM)
    FileUtils.rm_rf(destination)
    FileUtils.mkdir_p(destination)
    FileUtils.cp(
      source,
      File.join(destination, Assimp::Native::Platform.packaged_library_name)
    )

    license = File.join(SOURCE_DIR, "LICENSE")
    FileUtils.cp(license, File.join(destination, "ASSIMP-LICENSE.txt")) if File.file?(license)
    destination
  end

  def platform_gem_path
    platform = Gem::Platform.new(PLATFORM)
    File.join(ROOT, "assimp-ruby-#{Assimp::VERSION}-#{platform}.gem")
  end
end

module AssimpPackageSmoke
  extend Rake::FileUtilsExt
  module_function

  ROOT = File.expand_path("..", __dir__)

  def run(gem_path, label)
    raise "gem was not built: #{gem_path}" unless File.file?(gem_path)

    install_dir = File.join(ROOT, "tmp", "gem-smoke", label)
    FileUtils.rm_rf(install_dir)
    FileUtils.mkdir_p(install_dir)
    sh(
      "gem", "install", "--local", "--ignore-dependencies", "--no-document",
      "--install-dir", install_dir, gem_path
    )

    environment = {
      "GEM_HOME" => install_dir,
      "GEM_PATH" => [install_dir, *Gem.path].uniq.join(File::PATH_SEPARATOR),
      "ASSIMP_RUBY_SMOKE_HOME" => install_dir
    }
    Bundler.with_unbundled_env do
      sh(environment, RbConfig.ruby, File.join(ROOT, "script", "smoke_gem.rb"))
    end
  end
end

namespace :native do
  desc "Configure Assimp #{AssimpNativePackage::ASSIMP_VERSION}"
  task :configure do
    AssimpNativePackage.configure
  end

  desc "Compile the Assimp shared library"
  task :compile do
    AssimpNativePackage.compile
  end

  desc "Stage a shared library for the current platform gem"
  task :stage do
    AssimpNativePackage.stage
  end

  desc "Build a platform gem containing Assimp"
  task gem: :stage do
    Bundler.with_unbundled_env do
      sh({ "ASSIMP_RUBY_PLATFORM_GEM" => "1" }, "gem", "build", "assimp.gemspec")
    end
  end

  desc "Build, install, and execute the current platform gem"
  task smoke_gem: :gem do
    AssimpPackageSmoke.run(AssimpNativePackage.platform_gem_path, "platform")
  end
end

namespace :package do
  desc "Build the source gem"
  task :source_gem do
    Bundler.with_unbundled_env do
      sh("gem", "build", "assimp.gemspec")
    end
  end

  desc "Build, install, and execute the source gem against a system Assimp"
  task smoke_source: :source_gem do
    gem_path = File.join(__dir__, "..", "assimp-ruby-#{Assimp::VERSION}.gem")
    AssimpPackageSmoke.run(gem_path, "source")
  end
end
