# frozen_string_literal: true

RSpec.describe "native scene lifetime" do
  it "survives repeated import and collection" do
    skip "set ASSIMP_STRESS=1 and ASSIMP_LIBRARY_PATH to run the lifetime stress test" unless ENV["ASSIMP_STRESS"] == "1"

    source = File.binread(File.expand_path("fixtures/triangle.obj", __dir__))
    previous_stress = GC.stress
    GC.stress = true
    1000.times do
      scene = Assimp.import(source, hint: "obj")
      expect(scene.meshes.fetch(0).positions.bytesize).to eq(36)
    end
  ensure
    GC.stress = previous_stress
  end
end
