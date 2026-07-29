# frozen_string_literal: true

require "rubygems"

gem "assimp-ruby"
require "assimp"

smoke_home = File.realpath(ENV.fetch("ASSIMP_RUBY_SMOKE_HOME"))
loaded_gem = File.realpath(Gem.loaded_specs.fetch("assimp-ruby").full_gem_path)
unless loaded_gem.start_with?("#{smoke_home}#{File::SEPARATOR}")
  raise "loaded assimp-ruby from #{loaded_gem}, expected an installation under #{smoke_home}"
end

obj = <<~OBJ
  v 0 0 0
  v 1 0 0
  v 0 1 0
  f 1 2 3
OBJ
scene = Assimp.import(obj, hint: "obj", process: :fast)
mesh = scene.meshes.fetch(0)
raise "packaged import returned #{mesh.vertex_count} vertices" unless mesh.vertex_count == 3
raise "packaged import returned unexpected indices" unless mesh.indices.unpack("L<*") == [0, 1, 2]

puts "loaded #{File.basename(loaded_gem)} with Assimp #{Assimp.native_version.join(".")}"
