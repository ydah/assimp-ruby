# frozen_string_literal: true

RSpec.describe "Assimp import integration" do
  before do
    unless ENV["ASSIMP_LIBRARY_PATH"] || ENV["ASSIMP_INTEGRATION"]
      skip "set ASSIMP_LIBRARY_PATH to an Assimp 5.x shared library"
    end
  end

  let(:fixture_path) { File.expand_path("fixtures/triangle.obj", __dir__) }

  it "imports a file into detached packed Ruby data" do
    scene = Assimp.import(fixture_path)
    mesh = scene.meshes.fetch(0)

    expect(Assimp.native_version.first).to eq(5)
    expect(Assimp.native_version.fetch(2)).to be_between(0, 99)
    expect(Assimp.supports?("obj")).to be(true)
    expect(Assimp.supported_extensions).to include("obj")
    expect(mesh.vertex_count).to eq(3)
    expect(mesh.positions.unpack("e*")).to eq([0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0])
    expect(mesh.indices.unpack("L<*")).to eq([0, 1, 2])
    expect(mesh.aabb.min.to_a).to eq([0.0, 0.0, 0.0])
    expect(mesh.aabb.max.to_a).to eq([1.0, 1.0, 0.0])
    expect(mesh.positions).to be_frozen
    expect(scene.materials.fetch(mesh.material_index).name).to eq("TriangleMaterial")
  end

  it "imports memory with an extension hint" do
    scene = Assimp.import(File.binread(fixture_path), hint: "obj", process: :fast)

    expect(scene.meshes.fetch(0).primitive).to eq(:triangles)
  end

  it "raises an import error for malformed input" do
    expect { Assimp.import("not a model", hint: "obj") }.to raise_error(Assimp::ImportError)
  end

  it "invalidates raw views after the block" do
    raw = nil
    mesh = nil
    mesh_count = Assimp.open(fixture_path) do |scene|
      raw = scene
      mesh = scene.meshes.first
      expect(scene).to be_valid
      scene.meshes.length
    end

    expect(mesh_count).to eq(1)
    expect(raw).not_to be_valid
    expect { raw.native }.to raise_error(Assimp::ReleasedError)
    expect { mesh[:num_vertices] }.to raise_error(Assimp::ReleasedError)
  end

  it "imports ASCII and binary STL plus PLY" do
    ascii_stl = File.binread(File.expand_path("fixtures/triangle.stl", __dir__))
    binary_stl = File.binread(File.expand_path("fixtures/triangle_binary.stl", __dir__))
    ply = File.binread(File.expand_path("fixtures/triangle.ply", __dir__))

    expect(Assimp.import(ascii_stl, hint: "stl").meshes).not_to be_empty
    expect(Assimp.import(binary_stl, hint: "stl").meshes).not_to be_empty
    expect(Assimp.import(ply, hint: "ply").meshes).not_to be_empty
  end

  it "preserves the known unit cube bounds, vertices, and normals" do
    scene = Assimp.import(File.expand_path("fixtures/cube.obj", __dir__), process: :fast)
    mesh = scene.meshes.fetch(0)
    normal_counts = mesh.normals.unpack("e*").each_slice(3).tally

    expect(mesh.vertex_count).to eq(24)
    expect(mesh.index_count).to eq(36)
    expect(mesh.aabb.min.to_a).to eq([0.0, 0.0, 0.0])
    expect(mesh.aabb.max.to_a).to eq([1.0, 1.0, 1.0])
    expect(normal_counts).to eq(
      [0.0, 0.0, -1.0] => 4,
      [0.0, 0.0, 1.0] => 4,
      [0.0, -1.0, 0.0] => 4,
      [1.0, 0.0, 0.0] => 4,
      [0.0, 1.0, 0.0] => 4,
      [-1.0, 0.0, 0.0] => 4
    )
  end

  it "imports the committed Blender-compatible FBX fixture" do
    scene = Assimp.import(File.expand_path("fixtures/triangle.fbx", __dir__), process: :none)

    expect(scene.meshes.first.vertex_count).to eq(3)
    expect(scene.meshes.first.positions.unpack("e*")).to eq(
      [0.0, 0.0, 0.0, 1.0, 0.0, 0.0, 0.0, 1.0, 0.0]
    )
  end
end
