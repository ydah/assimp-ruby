# frozen_string_literal: true

module FixtureBuilder
  ROOT = File.expand_path("../fixtures", __dir__)
  TEXT_FILES = {
    "cube.obj" => <<~OBJ,
      o UnitCube
      v 0 0 0
      v 1 0 0
      v 1 1 0
      v 0 1 0
      v 0 0 1
      v 1 0 1
      v 1 1 1
      v 0 1 1
      vn 0 0 -1
      vn 0 0 1
      vn 0 -1 0
      vn 1 0 0
      vn 0 1 0
      vn -1 0 0
      f 1//1 3//1 2//1
      f 1//1 4//1 3//1
      f 5//2 6//2 7//2
      f 5//2 7//2 8//2
      f 1//3 2//3 6//3
      f 1//3 6//3 5//3
      f 2//4 3//4 7//4
      f 2//4 7//4 6//4
      f 3//5 4//5 8//5
      f 3//5 8//5 7//5
      f 4//6 1//6 5//6
      f 4//6 5//6 8//6
    OBJ
    "triangle.mtl" => <<~MTL,
      newmtl TriangleMaterial
      Kd 0.8 0.4 0.2
      d 1.0
    MTL
    "triangle.obj" => <<~OBJ,
      mtllib triangle.mtl
      o Triangle
      v 0.0 0.0 0.0
      v 1.0 0.0 0.0
      v 0.0 1.0 0.0
      vt 0.0 0.0
      vt 1.0 0.0
      vt 0.0 1.0
      vn 0.0 0.0 1.0
      usemtl TriangleMaterial
      f 1/1/1 2/2/1 3/3/1
    OBJ
    "triangle.ply" => <<~PLY,
      ply
      format ascii 1.0
      element vertex 3
      property float x
      property float y
      property float z
      element face 1
      property list uchar uint vertex_indices
      end_header
      0 0 0
      1 0 0
      0 1 0
      3 0 1 2
    PLY
    "triangle.stl" => <<~STL
      solid triangle
        facet normal 0 0 1
          outer loop
            vertex 0 0 0
            vertex 1 0 0
            vertex 0 1 0
          endloop
        endfacet
      endsolid triangle
    STL
  }.transform_values { |value| value.b.freeze }.freeze

  module_function

  def files
    TEXT_FILES.merge("triangle_binary.stl" => binary_stl)
  end

  def generate
    files.each do |name, content|
      path = File.join(ROOT, name)
      File.binwrite(path, content) unless File.file?(path) && File.binread(path) == content
    end
  end

  def stale
    files.filter_map do |name, content|
      path = File.join(ROOT, name)
      name unless File.file?(path) && File.binread(path) == content
    end
  end

  def binary_stl
    header = "assimp-ruby triangle".b.ljust(80, "\0")
    facet = [
      0, 0, 1,
      0, 0, 0,
      1, 0, 0,
      0, 1, 0
    ].pack("e*")
    header + [1].pack("L<") + facet + [0].pack("S<")
  end
  private_class_method :binary_stl
end
