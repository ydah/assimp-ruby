# frozen_string_literal: true

RSpec.describe "binding package boundary" do
  let(:specification) do
    Gem::Specification.load(File.expand_path("../assimp.gemspec", __dir__))
  end

  it "ships only FFI as a runtime dependency" do
    dependencies = specification.runtime_dependencies.to_h do |dependency|
      [dependency.name, dependency.requirement.to_s]
    end

    expect(dependencies).to eq("ffi" => "~> 1.17")
    expect(specification.executables).to be_empty
  end
end
