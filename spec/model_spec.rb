# frozen_string_literal: true

RSpec.describe Assimp::Scene do
  let(:identity) { Assimp::Matrix::IDENTITY }

  def translated(x, y, z)
    identity.dup.tap do |matrix|
      matrix[12] = x
      matrix[13] = y
      matrix[14] = z
    end
  end

  def mesh
    Assimp::Mesh.new(
      name: "triangle",
      material_index: 0,
      primitive: :triangles,
      positions: [0, 0, 0, 1, 0, 0, 0, 1, 0].pack("e*"),
      normals: nil,
      tangents: nil,
      uv_sets: [],
      colors: nil,
      indices: [0, 1, 2].pack("L<*"),
      bones: [],
      vertex_count: 3,
      aabb: Assimp::AABB.new(
        min: Assimp::Vec3.new(0.0, 0.0, 0.0),
        max: Assimp::Vec3.new(1.0, 1.0, 0.0)
      )
    )
  end

  it "folds the node hierarchy into mesh instance transforms" do
    source_mesh = mesh
    child = Assimp::Node.new(name: "child", matrix: translated(0, 3, 0), children: [], mesh_indices: [0])
    root = Assimp::Node.new(name: "root", matrix: translated(2, 0, 0), children: [child], mesh_indices: [])
    scene = described_class.new(
      name: "test", meshes: [source_mesh], materials: [], root:, animations: [], textures: [], flags: 0
    )

    instances = scene.each_mesh_instance.to_a
    expect(instances.length).to eq(1)
    expect(instances.first.first).to equal(source_mesh)
    expect(instances.first.last.values_at(12, 13, 14)).to eq([2.0, 3.0, 0.0])
    expect(scene.find_node("child")).to equal(child)
  end

  it "reports incomplete scenes without rejecting them" do
    scene = described_class.new(
      name: "", meshes: [], materials: [], root: nil, animations: [], textures: [], flags: 0x1
    )

    expect(scene).to be_incomplete
  end
end
