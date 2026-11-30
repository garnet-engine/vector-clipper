require "spec"
require "../src/garnet-vector-clipper"
alias NativeVector = Garnet::Vector

it "combines filled paths, preserving holes and separate input winding rules" do
  a = NativeVector::Path.rect(0, 0, 20, 20)
  b = NativeVector::Path.rect(5, 5, 10, 10)
  hole = NativeVector::Clipper.combine(a, b, :difference)
  hole.contains?(2.0, 2.0).should be_true
  hole.contains?(10.0, 10.0).should be_false
  NativeVector::Clipper.combine(a, a, :xor).contours.should be_empty
  NativeVector::Clipper.combine(a, b, :intersection).bounds.should eq({5.0, 5.0, 15.0, 15.0})
  NativeVector::Clipper.mesh(hole).not_nil!.should be_a(Garnet::Graphics::Mesh)
end

it "handles crossing contours, offsets and tightly spaced shared edges" do
  bow = NativeVector::Path.build { |p| p.move_to(0, 0); p.line_to(10, 10); p.line_to(0, 10); p.line_to(10, 0); p.close }
  NativeVector::Clipper.mesh(bow, rule: :even_odd).should_not be_nil
  NativeVector::Clipper.offset(NativeVector::Path.rect(0, 0, 10, 10), 2, join: :miter).bounds.should eq({-2.0, -2.0, 12.0, 12.0})
  combined = NativeVector::Clipper.combine(NativeVector::Path.rect(0, 0, 10, 10), NativeVector::Path.rect(10, 0, 10, 10), :union)
  combined.contours.size.should eq(1)
  combined.contains?(10.0, 5.0).should be_true
end
