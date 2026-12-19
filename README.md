<div align="center">

# assimp-ruby

<p align="center">
  <a href="https://rubygems.org/gems/assimp-ruby"><img src="https://img.shields.io/gem/v/assimp-ruby?style=flat-square&amp;label=gem&amp;color=319e8c&amp;logo=rubygems&amp;logoColor=white" alt="RubyGems version"></a>
  <a href="https://rubygems.org/gems/assimp-ruby"><img src="https://img.shields.io/gem/dt/assimp-ruby?style=flat-square&amp;label=downloads&amp;color=4d69af" alt="Total RubyGems downloads"></a>
  <a href="https://rubygems.org/gems/assimp-ruby"><img src="https://img.shields.io/badge/Ruby-3.2%2B-cc342d?style=flat-square&amp;logo=ruby&amp;logoColor=white" alt="Ruby &gt;= 3.2.0"></a>
  <a href="https://github.com/ydah/assimp-ruby/actions/workflows/main.yml"><img src="https://img.shields.io/github/actions/workflow/status/ydah/assimp-ruby/main.yml?style=flat-square&amp;branch=main&amp;label=CI" alt="CI status"></a>
  <a href="LICENSE.txt"><img src="https://img.shields.io/badge/license-MIT-356aa0?style=flat-square" alt="MIT license"></a>
</p>

<p align="center">
  <a href="https://github.com/ydah/assimp-ruby/actions/workflows/codeql.yml"><img src="https://img.shields.io/github/actions/workflow/status/ydah/assimp-ruby/codeql.yml?style=flat-square&amp;branch=main&amp;label=CodeQL" alt="CodeQL status"></a>
  <a href="https://github.com/ydah/assimp-ruby/issues"><img src="https://img.shields.io/github/issues/ydah/assimp-ruby?style=flat-square&amp;label=issues" alt="Open issues"></a>
</p>

<p align="center">
  <a href="#requirements">Requirements</a> · <a href="#development">Development</a> · <a href="#license">License</a>
</p>

</div>

Ruby bindings for [Assimp](https://github.com/assimp/assimp), providing one
import API for OBJ, FBX, STL, PLY, DAE, 3DS, glTF, and the other formats
supported by Assimp.

`Assimp.import` copies native scene data into packed Ruby strings and immutable
Ruby objects, then immediately calls `aiReleaseImport`. Returned scenes do not
retain pointers or other native resources.

## Requirements

- Ruby 3.2 or newer
- `ffi` 1.17

Install the gem:

```sh
bundle add assimp-ruby
```

Platform gems bundle Assimp 5.4.3 for x86-64 and ARM64 Linux, Intel and Apple
Silicon macOS, and x64 Windows. The source gem remains available for other
platforms and searches the system for `assimp`, `libassimp.so.5`, or
`libassimp.5.dylib`. Set an explicit path when Assimp is installed elsewhere:

```sh
export ASSIMP_LIBRARY_PATH=/path/to/libassimp.so.5
```

The major version is checked when the first import runs. Assimp 6.x is rejected
because its ABI differs from the 5.x ABI.

## Importing

```ruby
require "assimp"

scene = Assimp.import("model.fbx")
scene = Assimp.import(
  "model.obj",
  process: %i[triangulate gen_smooth_normals flip_uvs]
)

bytes = File.binread("mesh.stl")
scene = Assimp.import(bytes, hint: "stl")
```

Memory and IO inputs require an extension hint. File imports should be used
when a format needs to resolve external resources such as MTL files or images.

The post-process presets are:

- `:realtime` (default): triangulation, vertex joining, smooth normals,
  tangents, bone-weight limiting, cache optimization, and primitive sorting
- `:fast`: triangulation, vertex joining, and generated normals
- `:none`: no post-processing

Every key in `Assimp::POST_PROCESS` can also be passed in an explicit array.

## Scene data

```ruby
scene.meshes
scene.materials
scene.root
scene.animations
scene.textures
scene.incomplete?

scene.each_mesh_instance do |mesh, world_matrix|
  # world_matrix is a 16-element, column-major array
end
```

Mesh attributes are little-endian packed strings:

- `positions`, `normals`: `f32x3`
- `tangents`: `f32x4`, including handedness in `w`
- `uv_sets`: `f32x2`
- `colors`: `f32x4`
- `indices`: `u32`

```ruby
mesh = scene.meshes.first
positions = mesh.positions.unpack("e*")
indices = mesh.indices.unpack("L<*")
mesh.aabb
mesh.bones
```

Materials expose normalized common values and retain every native key-value
property as an escape hatch:

```ruby
material = scene.materials.first
material.name
material.base_color
material.metallic
material.roughness
material.opacity
material.two_sided?

texture = material.texture(:diffuse)
texture.path
texture.embedded_index

material["$clr.diffuse"]
material["$tex.file", semantic: 1, index: 0]
```

Animation values use `Assimp::Vec3` and `Assimp::Quat` (`x, y, z, w`):

```ruby
animation = scene.animations.first
animation.duration_ticks
animation.effective_ticks_per_second
animation.channels.first.rotation_keys
```

## Embedded images

Compressed embedded images retain their encoded bytes and format hint. Raw
images retain Assimp's BGRA bytes together with their width and height.
Applications can pass this neutral data to an image library of their choice.

## Raw mode

For very large files, block-scoped raw access avoids the Ruby copy:

```ruby
Assimp.open("large.fbx") do |raw|
  raw.native    # guarded Assimp::Native::Scene view
  raw.meshes    # guarded non-owning FFI struct views
end
```

All top-level raw views raise `Assimp::ReleasedError` when used after the block
exits. Nested native structs and pointers must not be retained beyond the block.

## Development

```sh
bundle install
bundle exec rake

ASSIMP_LIBRARY_PATH=/path/to/libassimp.so.5 bundle exec rspec
ASSIMP_LIBRARY_PATH=/path/to/libassimp.so.5 \
  ASSIMP_STRESS=1 bundle exec rspec spec/stress_spec.rb
```

The stress suite performs 1,000 imports under `GC.stress`. Test fixtures cover
OBJ, ASCII and binary STL, PLY, and FBX. Regenerate deterministic text/binary
fixtures with `bundle exec rake fixtures:generate`. ABI checks verify all
generated Assimp 5.4 struct layouts against a C compiler.

Build and smoke-test a native platform gem from Assimp 5.4.3:

```sh
bundle exec rake native:smoke_gem
```

Set `ASSIMP_SOURCE_DIR` to reuse an Assimp source checkout, or
`ASSIMP_LIBRARY_PATH` to package an already-built compatible shared library.
Tagged releases build and verify source plus platform gems for all five
supported platform/architecture combinations before publishing.

## License

The gem is available under the [MIT License](LICENSE.txt).
