require "garnet-vector"
require "clipper"

module Garnet::Vector::Clipper
  extend self
  alias G = Garnet::Graphics

  private def paths(path : Path, tolerance, limit)
    raise ArgumentError.new("Vertex limit must be positive") unless limit > 0
    count = 0
    contours = path.contours(tolerance).select do |points|
      count += points.size
      raise ArgumentError.new("Polygon input vertex limit exceeded") if count > limit
      points.size >= 3
    end
    ::Clipper::Paths.new(contours)
  end

  private def filled(path, rule, tolerance, precision, limit)
    source = paths(path, tolerance, limit)
    source.combine(::Clipper::Paths.new([] of Array(Point)), :union, rule.even_odd? ? ::Clipper::FillRule::EvenOdd : ::Clipper::FillRule::NonZero, precision)
  end

  private def path(polygons)
    Path.build do |builder|
      polygons.to_a.each do |points|
        next if points.empty?
        builder.move_to(*points.first)
        points.skip(1).each { |point| builder.line_to(*point) }
        builder.close
      end
    end
  end

  def combine(subject : Path, clip : Path, operation : ::Clipper::Operation, subject_rule : FillRule = FillRule::NonZero, clip_rule : FillRule = FillRule::NonZero, tolerance : Float64 = 0.01, precision : Int32 = 6, max_vertices : Int32 = 65_536) : Path
    a = filled(subject, subject_rule, tolerance, precision, max_vertices)
    b = filled(clip, clip_rule, tolerance, precision, max_vertices)
    path(a.combine(b, operation, :non_zero, precision))
  end

  def offset(source : Path, distance : Number, rule : FillRule = FillRule::NonZero, join : ::Clipper::Join = ::Clipper::Join::Round, tolerance : Float64 = 0.01, precision : Int32 = 6, miter_limit : Float64 = 2.0, max_vertices : Int32 = 65_536) : Path
    polygons = filled(source, rule, tolerance, precision, max_vertices)
    path(polygons.offset(distance, join: join, precision: precision, miter_limit: miter_limit, arc_tolerance: tolerance))
  end

  # Triangulates the filled contours of *source*, returning `nil` for empty geometry.
  #
  # *tolerance* controls curve flattening and *max_vertices* bounds the input
  # vertex count. Raises `ArgumentError` when that count exceeds the limit.
  def mesh(source : Path, rule : FillRule = FillRule::NonZero, tolerance : Float64 = 0.01, precision : Int32 = 6, max_vertices : Int32 = 65_536) : Garnet::Graphics::Mesh?
    polygons = filled(source, rule, tolerance, precision, max_vertices)
    positions = [] of Float32
    indices = [] of UInt32
    polygons.triangulate(precision).to_a.each do |triangle|
      raise ::Clipper::Error.new("Expected triangulated geometry") unless triangle.size == 3
      triangle.each do |point|
        index = (positions.size//2).to_u32
        positions << point[0].to_f32 << point[1].to_f32
        indices << index
      end
    end
    return nil if positions.empty?
    G::Mesh.new(G::Stream(Float32).new(positions), G::Stream(Float32).new(Array(Float32).new(positions.size, 0_f32)), G::Stream(UInt32).new(indices))
  end

  # The native tessellator produces the same neutral mesh/material as Shape.
  class Shape < Garnet::Vector::Shape
    def mesh(tolerance : Float64 = 0.1) : Garnet::Graphics::Mesh?
      Clipper.mesh(path, rule, tolerance)
    end
  end
end
