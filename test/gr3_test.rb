# frozen_string_literal: true

require_relative 'test_helper'
require_relative '../lib/gr3'
require 'open3'

class GR3Test < Test::Unit::TestCase
  def setup
    GR3.init(nil)
  rescue StandardError => e
    omit "GR3 isn't available: #{e.message}"
  end

  def teardown
    GR3.terminate
  end

  def test_gr3_ffi_lib
    assert_kind_of String, GR3.ffi_lib
  end

  def test_gr3_geterror
    assert_kind_of Array, GR3.geterror
  end

  def test_version
    assert_kind_of String, GR3::VERSION
  end

  def test_getstringmethod
    assert_equal 'GR3_ERROR_INVALID_VALUE', GR3.geterrorstring(1)
    assert_kind_of String, GR3.getrenderpathstring
  end

  def test_getimage
    assert_equal [0, 0, 0, 255, 0, 0, 0, 255, 0, 0, 0, 255, 0, 0, 0, 255],
                 GR3.getimage(2, 2, true)
    assert_equal [0, 0, 0, 0, 0, 0], GR3.getimage(2, 1, false)
  end

  def test_getimage_requires_positive_integer_dimensions
    [[-1, -1], [-1, 1], [0, 1], [1, 0], [1.0, 1]].each do |width, height|
      assert_raise(ArgumentError) { GR3.getimage(width, height) }
    end
  end

  def test_alphamode
    GR3.setalphamode(1)
    assert_equal 1, GR3.getalphamode
    GR3.setalphamode(0)
    assert_equal 0, GR3.getalphamode
  end

  def test_lightsources
    # Test set/get lightsources
    # Note: getlightsources returns [num_lights, positions, colors]
    # positions and colors are arrays of floats

    # Set 1 light
    GR3.setlightsources(1, [0, 0, 1], [1, 1, 1])
    num, pos, col = GR3.getlightsources(1)
    assert_equal 1, num
    assert_equal [0.0, 0.0, 1.0], pos[0]
    assert_equal [1.0, 1.0, 1.0], col[0]
  end

  def test_prefixed_gr3_method_uses_the_same_array_type
    position = [0.125, 0.25, 0.5]
    color = Numo::SFloat[0.5, 0.25, 0.125]
    GR3.gr3_setlightsources(1, position, color)

    assert_equal [1, [position], [color.to_a]], GR3.getlightsources(1)
  end

  def test_getlightsources_can_count_lights_without_reading_them
    GR3.setlightsources(2, [0, 0, 1, 0, 1, 0], [1, 0, 0, 0, 1, 0])

    assert_equal [2, [], []], GR3.getlightsources(0)
    assert_equal [1, [[0, 0, 1]], [[1, 0, 0]]], GR3.getlightsources(1)
  end

  def test_cameraprojectionparameters
    GR3.setcameraprojectionparameters(45.0, 0.1, 100.0)
    vfov, znear, zfar = GR3.getcameraprojectionparameters
    assert_in_delta 45.0, vfov, 0.001
    assert_in_delta 0.1, znear, 0.001
    assert_in_delta 100.0, zfar, 0.001
  end

  def test_viewmatrix
    assert_equal 16, GR3.getviewmatrix.length
  end

  def test_lightparameters
    GR3.setlightparameters(0.2, 0.6, 0.3, 20.0)
    params = GR3.getlightparameters
    assert_in_delta 0.2, params[0], 0.001
    assert_in_delta 0.6, params[1], 0.001
    assert_in_delta 0.3, params[2], 0.001
    assert_in_delta 20.0, params[3], 0.001
  end

  def test_clipping
    GR3.setclipping(0.1, 0.9, 0.1, 0.9, 0.1, 0.9)
    clipping = GR3.getclipping
    assert_equal 6, clipping.length
    assert_in_delta 0.1, clipping[0], 0.001
    assert_in_delta 0.9, clipping[1], 0.001
  end

  def test_mesh_lifecycle
    mesh = GR3.createmesh(3, triangle_vertices, triangle_normals, triangle_colors)
    assert_kind_of Integer, mesh
    assert_nothing_raised do
      GR3.drawmesh(mesh, 1, [0, 0, 0], [0, 0, 1], [0, 1, 0], [1, 1, 1], [1, 1, 1])
    end
  ensure
    GR3.deletemesh(mesh) if mesh
  end

  def test_init_with_integer_attributes
    GR3.terminate
    attributes = [GR3::IA_FRAMEBUFFER_WIDTH, 128, GR3::IA_END_OF_LIST]
    assert_equal 0, GR3.init(attributes)
  end

  def test_init_terminates_ruby_attribute_lists_before_calling_gr3
    lists = []
    init = ->(attributes) { lists << attributes.unpack('l*'); 0 }
    width = GR3::IA_FRAMEBUFFER_WIDTH
    last = GR3::IA_END_OF_LIST
    with_ffi_stub(:gr3_init, init) do
      assert_equal 0, GR3.init([])
      assert_equal 0, GR3.init([width, 128])
      assert_equal 0, GR3.gr3_init(Numo::Int32[width, 128, last])
      assert_equal 0, GR3.init([width, 0])
      assert_raise(ArgumentError) { GR3.init([width]) }
    end
    assert_equal [[last], [width, 128, last], [width, 128, last], [width, 0, last]], lists

    GR3.terminate
    assert_equal 0, GR3.init([width, 128])
  end

  def test_indexed_mesh_lifecycle
    mesh = GR3.createindexedmesh(
      3, triangle_vertices, triangle_normals, triangle_colors, 3, [0, 1, 2]
    )
    assert_kind_of Integer, mesh
  ensure
    GR3.deletemesh(mesh) if mesh
  end

  def test_nocopy_mesh_with_ruby_buffers
    mesh = GR3.createmesh_nocopy(3, triangle_vertices, triangle_normals, triangle_colors)
    assert_kind_of Integer, mesh
  ensure
    GR3.deletemesh(mesh) if mesh
  end

  def test_nocopy_indexed_mesh_with_ruby_buffers
    mesh = GR3.createindexedmesh_nocopy(
      3, triangle_vertices, triangle_normals, triangle_colors, 3, Numo::Int32[0, 1, 2]
    )
    assert_kind_of Integer, mesh
  ensure
    GR3.deletemesh(mesh) if mesh
  end

  def test_nocopy_mesh_rejects_mixed_buffer_ownership
    assert_raise(ArgumentError) do
      GR3.createmesh_nocopy(3, Fiddle::NULL, triangle_normals, triangle_colors)
    end
  end

  def test_prefixed_nocopy_mesh_copies_ruby_buffers
    mesh = GRCommons::Fiddley::MemoryPointer.new(:int)
    native_nocopy = ->(*) { flunk 'The native no-copy function received a Ruby buffer' }
    with_ffi_stub(:gr3_createmesh_nocopy, native_nocopy) do
      assert_equal 0, GR3.gr3_createmesh_nocopy(mesh, 3, triangle_vertices, triangle_normals, triangle_colors)
      GR3.deletemesh(mesh.read_int)
      assert_raise(ArgumentError) do
        GR3.gr3_createmesh_nocopy(mesh, 3, Fiddle::NULL, triangle_normals, triangle_colors)
      end
    end
  end

  def test_prefixed_nocopy_indexed_mesh_copies_ruby_buffers_and_packs_indices_as_integers
    mesh = GRCommons::Fiddley::MemoryPointer.new(:int)
    native_nocopy = ->(*) { flunk 'The native no-copy function received a Ruby buffer' }
    create = ->(_mesh, _count, _vertices, _normals, _colors, _index_count, indices) do
      assert_equal [0, 1, 2], indices.unpack('l*')
      0
    end
    with_ffi_stub(:gr3_createindexedmesh_nocopy, native_nocopy) do
      with_ffi_stub(:gr3_createindexedmesh, create) do
        assert_equal 0, GR3.gr3_createindexedmesh_nocopy(
          mesh, 3, triangle_vertices, triangle_normals, triangle_colors, 3, [0, 1, 2]
        )
      end
    end
  end

  def test_nocopy_mesh_resolves_to_gr_buffers_before_transferring_ownership
    packed_vertices = triangle_vertices.pack('f*')
    vertices = Object.new
    vertices.define_singleton_method(:to_gr) { packed_vertices }
    native_nocopy = ->(*) { flunk 'The native no-copy function received a Ruby buffer' }

    with_ffi_stub(:gr3_createmesh_nocopy, native_nocopy) do
      mesh = GR3.createmesh_nocopy(3, vertices, triangle_normals, triangle_colors)
      GR3.deletemesh(mesh)
      output = GRCommons::Fiddley::MemoryPointer.new(:int)
      assert_equal 0, GR3.gr3_createmesh_nocopy(output, 3, vertices, triangle_normals, triangle_colors)
      GR3.deletemesh(output.read_int)
    end
  end

  def test_surface_mesh_lifecycle
    mesh = GR3.createsurfacemesh(2, 2, [0, 1], [0, 1], [0, 1, 1, 0])
    assert_kind_of Integer, mesh
  ensure
    GR3.deletemesh(mesh) if mesh
  end

  def test_surface_rejects_short_coordinate_buffers
    native = ->(*) { flunk 'The native surface renderer received a short coordinate buffer' }
    with_ffi_stub(:gr3_surface, native) do
      assert_raise(ArgumentError) { GR3.surface([0, 1], [0, 1], [[0, 1], [1]], 3) }
      assert_raise(ArgumentError) { GR3.gr3_surface(2, 2, [0], [0, 1], [0, 1, 1, 0], 3) }
    end

    mesh = GRCommons::Fiddley::MemoryPointer.new(:int)
    with_ffi_stub(:gr3_createsurfacemesh, native) do
      assert_raise(ArgumentError) { GR3.createsurfacemesh(2, 2, [0, 1], Numo::SFloat[0], [0, 1, 1, 0]) }
      assert_raise(ArgumentError) { GR3.gr3_createsurfacemesh(mesh, 2, 2, [0, 1], [0, 1], [0].pack('f*'), 0) }
    end
  end

  def test_tube_mesh_lifecycle
    points = [0, 0, 0, 0, 0, 1]
    colors = [1, 0, 0, 0, 1, 0]
    radii = [0.1, 0.1]
    mesh = GR3.createtubemesh(2, points, colors, radii, 3, 6)
    assert_kind_of Integer, mesh
    assert_nothing_raised { GR3.drawtubemesh(2, points, colors, radii, 3, 6) }
  ensure
    GR3.deletemesh(mesh) if mesh
  end

  def test_projection_and_surface_options
    GR3.setprojectiontype(GR3::PROJECTION_ORTHOGRAPHIC)
    assert_equal GR3::PROJECTION_ORTHOGRAPHIC, GR3.getprojectiontype
    GR3.setprojectiontype(GR3::PROJECTION_PERSPECTIVE)
    assert_equal GR3::PROJECTION_PERSPECTIVE, GR3.getprojectiontype

    option = GR3::SURFACE_NORMALS | GR3::SURFACE_GRCOLOR
    GR3.setsurfaceoption(option)
    assert_equal option, GR3.getsurfaceoption
  end

  def test_native_errors_are_reported
    error = assert_raise(RuntimeError) do
      GR3.setcameraprojectionparameters(0, 0.1, 100)
    end
    assert_match(/GR3_ERROR_INVALID_VALUE/, error.message)
  end

  def test_isosurface_mesh_lifecycle
    mesh = GR3.createisosurfacemesh(voxel_grid, nil, nil, 32_768)
    assert_kind_of Integer, mesh
  ensure
    GR3.deletemesh(mesh) if mesh
  end

  def test_triangulate_reads_numo_voxels_as_unsigned_shorts
    triangles = GRCommons::Fiddley::MemoryPointer.new(:pointer)
    grid = Numo::UInt16[[[0, 0], [0, 0]], [[65_535, 65_535], [65_535, 65_535]]]
    count = GR3.triangulate(grid, 32_768, 2, 2, 2, 4, 2, 1, 1, 1, 1, 0, 0, 0, triangles)

    assert_equal 2, count
  ensure
    GR3.free(triangles.read_pointer) if triangles
  end

  def test_prefixed_triangulateindexed_reads_ruby_voxels_as_unsigned_shorts
    vertices = GRCommons::Fiddley::MemoryPointer.new(:pointer)
    normals = GRCommons::Fiddley::MemoryPointer.new(:pointer)
    indices = GRCommons::Fiddley::MemoryPointer.new(:pointer)
    num_vertices = GRCommons::Fiddley::MemoryPointer.new(:uint)
    num_indices = GRCommons::Fiddley::MemoryPointer.new(:uint)
    grid = [0, 0, 0, 0, 65_535, 65_535, 65_535, 65_535]
    GR3.gr3_triangulateindexed(grid, 32_768, 2, 2, 2, 4, 2, 1, 1, 1, 1, 0, 0, 0,
                              num_vertices, vertices, normals, num_indices, indices)

    assert_equal [4, 6], [num_vertices.read_uint, num_indices.read_uint]
  ensure
    [vertices, normals, indices].compact.each { |output| GR3.free(output.read_pointer) }
  end

  def test_slice_mesh_lifecycle
    meshes = GR3.createslicemeshes(voxel_grid)
    assert_equal 3, meshes.length
    assert(meshes.all? { |mesh| mesh.is_a?(Integer) })
  ensure
    meshes&.compact&.each { |mesh| GR3.deletemesh(mesh) }
  end

  def test_draw_slice_helpers
    assert_nothing_raised do
      GR3.drawslicemeshes(voxel_grid, 0.25, nil, 0.75)
    end
  end

  def test_slice_helpers_accept_grjl_keyword_options
    meshes = GR3.createslicemeshes(voxel_grid, y: 0.25, step: [1, 1, 1])
    assert_nil meshes[0]
    assert_kind_of Integer, meshes[1]
    assert_nil meshes[2]

    draw_calls = []
    draw = lambda do |_mesh, _count, position, _direction, _up, color, _scale|
      draw_calls << [position.unpack('f*'), color.unpack('f*')]
    end
    with_ffi_stub(:gr3_drawmesh, draw) do
      GR3.drawslicemeshes(voxel_grid, z: 0.25, position: [1, 0, 0], color: [1, 0, 0])
      GR3.drawxslicemesh(voxel_grid, 0.25, step: [1, 1, 1], position: [0, 1, 0], color: [0, 1, 0])
    end
    assert_equal [[[1, 0, 0], [1, 0, 0]], [[0, 1, 0], [0, 1, 0]]], draw_calls
  ensure
    meshes&.compact&.each { |mesh| GR3.deletemesh(mesh) }
  end

  def test_draw_slice_helpers_supply_color_components_for_the_active_alpha_mode
    colors = []
    draw = ->(_mesh, _count, _position, _direction, _up, color, _scale) { colors << color.unpack('f*') }
    with_ffi_stub(:gr3_drawmesh, draw) do
      GR3.setalphamode(GR3::TRANSPARENCY_TRANSMIT)
      GR3.drawxslicemesh(voxel_grid)
      GR3.drawyslicemesh(voxel_grid, 0.5, nil, nil, [0, 0, 0], [0, 0, 1], [0, 1, 0], [1, 0, 0, 0.5])
      GR3.setalphamode(GR3::TRANSPARENCY_FILTER)
      GR3.drawzslicemesh(voxel_grid)
      GR3.drawslicemeshes(voxel_grid, 0.5, nil, 0.5)
    end

    assert_equal [[1, 1, 1, 1], [1, 0, 0, 0.5], [1, 1, 1, 1, 1, 1],
                  [1, 1, 1, 1, 1, 1], [1, 1, 1, 1, 1, 1]], colors
  end

  def test_draw_slice_helpers_release_every_mesh_after_a_draw_error
    deleted = []
    delete_mesh = GR3::FFI.method(:gr3_deletemesh)
    delete = ->(mesh) { deleted << mesh; delete_mesh.call(mesh) }
    draw = ->(*) { raise ArgumentError, 'draw failed' }

    with_ffi_stub(:gr3_drawmesh, draw) do
      with_ffi_stub(:gr3_deletemesh, delete) do
        assert_raise(ArgumentError) { GR3.drawxslicemesh(voxel_grid) }
        assert_equal 1, deleted.size
        deleted.clear
        assert_raise(ArgumentError) { GR3.drawslicemeshes(voxel_grid) }
        assert_equal 3, deleted.uniq.size
      end
    end
  end

  def test_createslicemeshes_releases_completed_meshes_after_a_creation_error
    deleted = []
    delete_mesh = GR3::FFI.method(:gr3_deletemesh)
    delete = ->(mesh) { deleted << mesh; delete_mesh.call(mesh) }
    create = ->(*) { raise ArgumentError, 'creation failed' }

    with_ffi_stub(:gr3_createyslicemesh, create) do
      with_ffi_stub(:gr3_deletemesh, delete) do
        assert_raise(ArgumentError) { GR3.createslicemeshes(voxel_grid) }
        assert_equal 1, deleted.size
      end
    end
  end

  def test_surface_and_isosurface_helpers
    assert_nil GR3.surface([0, 1], [0, 1], [0, 1, 1, 0], 3)

    data = Numo::DFloat[[[0, 0], [0, 0]], [[1, 1], [1, 1]]]
    assert_nil GR3.isosurface(data)
    assert_nil GR3.isosurface(data, 0.25, [1, 0, 0], [4, 2, 1])
  end

  def test_volume_requires_a_nonempty_three_dimensional_grid
    volume = ->(*) { flunk 'The native volume renderer received an unsupported grid' }
    with_ffi_stub(:gr_volume, volume) do
      [[2, 2], [2, 2, 2, 2], [0, 2, 2]].each do |shape|
        assert_raise(ArgumentError) { GR3.volume(Numo::SFloat.zeros(*shape), GR3::VOLUME_MIP) }
      end
      assert_raise(ArgumentError) { GR3.volume([[[0, 1], [1]]], GR3::VOLUME_MIP) }
    end
  end

  def test_volume_packs_the_x_axis_contiguously
    grid = Array.new(2) do |x|
      Array.new(3) { |y| Array.new(4) { |z| 100 * x + 10 * y + z } }
    end
    volume = lambda do |nx, ny, nz, values, algorithm, dmin, dmax|
      assert_equal [2, 3, 4, GR3::VOLUME_MIP], [nx, ny, nz, algorithm]
      assert_equal [0, 100, 10, 110, 20, 120, 1, 101, 11, 111, 21, 121,
                    2, 102, 12, 112, 22, 122, 3, 103, 13, 113, 23, 123], values.unpack('d*')
      dmin.write_double(0)
      dmax.write_double(123)
    end
    with_ffi_stub(:gr_volume, volume) do
      assert_equal [0, 123], GR3.volume(grid, GR3::VOLUME_MIP)
      assert_equal [0, 123], GR3.volume(Numo::SFloat.cast(grid), GR3::VOLUME_MIP)
    end
  end

  def test_volume_rejects_unsupported_algorithms
    volume = ->(*) { flunk 'The native volume renderer received an unsupported algorithm' }
    with_ffi_stub(:gr_volume, volume) do
      [-1, 3, 1.5].each do |algorithm|
        assert_raise(ArgumentError) { GR3.volume([[[0, 1]]], algorithm) }
      end
    end
  end

  def test_gr3_runs_with_ruby_arrays_without_loading_numo
    script = <<~'RUBY'
      require 'gr3'

      grid = [[[0, 0], [0, 0]], [[1, 1], [1, 1]]]
      GR3.init(nil)
      GR3.volume(grid, GR3::VOLUME_MIP)
      GR3.isosurface(grid)
      GR3.drawslicemeshes(grid)
      GR3.drawmolecule([[0, 0, 0], [1, 0, 0]])
      GR3.terminate

      abort 'GR3 loaded Numo' if defined?(Numo)
    RUBY

    lib = File.expand_path('../lib', __dir__)
    stdout, stderr, status = Open3.capture3(RbConfig.ruby, '-I', lib, '-e', script)
    assert_predicate status, :success?, stdout + stderr
  end

  def test_isosurface_defaults_to_contiguous_voxel_strides
    data = Numo::SFloat[[[0, 0], [0, 0]], [[1, 1], [1, 1]]]
    GR3.isosurface(data)
    default_image = GR3.getimage(32, 32)

    GR3.isosurface(data, 0.5, nil, [4, 2, 1])
    explicit_image = GR3.getimage(32, 32)

    assert(explicit_image.each_slice(4).any? { |_, _, _, alpha| alpha.positive? })
    assert(default_image == explicit_image, 'Default and explicit contiguous strides should render the same image')

    strides = GRCommons::Fiddley::MemoryPointer.new(:int, 3)
    strides.write_array_of_int([4, 2, 1])
    GR3.gr3_isosurface(2, 2, 2, data, 0.5, [1, 1, 1], strides)
    assert_equal explicit_image, GR3.getimage(32, 32)
  end

  def test_isosurface_rejects_shapes_and_strides_the_native_renderer_cannot_read
    draw = ->(*) { flunk 'The native isosurface renderer received an unsupported grid' }
    with_ffi_stub(:gr3_isosurface, draw) do
      assert_raise(ArgumentError) { GR3.isosurface(Numo::SFloat.zeros(2, 3, 4)) }
      assert_raise(ArgumentError) { GR3.isosurface(Numo::SFloat.zeros(2, 2, 2, 2)) }
      assert_raise(ArgumentError) { GR3.isosurface(Numo::SFloat.zeros(1, 1, 1)) }
      assert_raise(ArgumentError) { GR3.isosurface(Numo::SFloat.zeros(2, 2, 2), 0.5, nil, [8, 2, 1]) }
      assert_raise(ArgumentError) { GR3.gr3_isosurface(2, 3, 4, Numo::SFloat.zeros(2, 3, 4), 0.5, nil, nil) }
    end
  end

  def test_isosurface_rejects_short_voxel_color_and_stride_buffers
    draw = ->(*) { flunk 'The native isosurface renderer received a short buffer' }
    grid = Numo::SFloat.zeros(2, 2, 2)

    with_ffi_stub(:gr3_isosurface, draw) do
      assert_raise(ArgumentError) { GR3.isosurface(grid, 0.5, [1, 0]) }
      assert_raise(ArgumentError) { GR3.gr3_isosurface(2, 2, 2, [0], 0.5, nil, nil) }
      assert_raise(ArgumentError) { GR3.gr3_isosurface(2, 2, 2, grid, 0.5, [1].pack('f*'), nil) }
      assert_raise(ArgumentError) { GR3.gr3_isosurface(2, 2, 2, grid, 0.5, nil, [4, 2].pack('i!*')) }
      assert_raise(ArgumentError) { GR3.gr3_isosurface(2, 2, 2, grid, 0.5, nil, [8, 2, 1]) }
    end
  end

  def test_isosurface_rejects_strides_that_overrun_the_native_buffer_even_with_padded_data
    draw = ->(*) { flunk 'The native isosurface renderer received strides for a padded grid' }
    padded_data = Array.new(12, 0.0)
    strides = GRCommons::Fiddley::MemoryPointer.new(:int, 3)
    strides.write_array_of_int([8, 2, 1])

    with_ffi_stub(:gr3_isosurface, draw) do
      assert_raise(ArgumentError) { GR3.gr3_isosurface(2, 2, 2, padded_data, 0.5, nil, [8, 2, 1]) }
      assert_raise(ArgumentError) { GR3.gr3_isosurface(2, 2, 2, padded_data, 0.5, nil, strides) }
    end
  end

  def test_draw_molecule_with_default_and_explicit_attributes
    positions = [[-1, 0, 0], [1, 0, 1]]
    assert_nil GR3.drawmolecule(positions, nil, nil, nil, nil, nil, nil, true, 30, 45)
    assert_nil GR3.drawmolecule(
      positions, [[1, 0, 0], [0, 1, 0]], [0.2, 0.3], nil,
      0.05, [0.5, 0.5, 0.5], 1.2, false
    )
  end

  def test_drawmolecule_validates_coordinate_triples_before_drawing
    calls = []
    draw = ->(n, positions, *) { calls << [n, positions.unpack('f*')] }
    with_ffi_stub(:gr3_drawmolecule, draw) do
      GR3.drawmolecule([1, 2, 3, 4, 5, 6], nil, nil, nil, nil, nil, nil, false)
      GR3.drawmolecule(Numo::SFloat[[1, 2, 3], [4, 5, 6]])
      assert_nil GR3.drawmolecule([])

      [[1, 2], [[1, 2], [3, 4]], [[1, 2, 3], [4, 5]], [[[1, 2, 3]]]].each do |positions|
        assert_raise(ArgumentError) { GR3.drawmolecule(positions) }
        assert_raise(ArgumentError) { GR3.drawmolecule(positions, nil, nil, nil, nil, nil, nil, false) }
      end
    end

    assert_equal [[2, [1, 2, 3, 4, 5, 6]]] * 2, calls
  end

  def test_drawmolecule_skips_the_native_bond_batch_when_there_are_no_bonds
    cutoffs = []
    draw = ->(_n, _positions, _colors, _radii, _radius, _color, cutoff) { cutoffs << cutoff }
    with_ffi_stub(:gr3_drawmolecule, draw) do
      GR3.drawmolecule([[0, 0, 0]])
      GR3.drawmolecule([[0, 0, 0], [0, 0, 10]])
      GR3.drawmolecule([[0, 0, 0], [0, 0, 1]])
      GR3.drawmolecule([[0, 0, -0.25], [0, 0, 0.25]])
      GR3.drawmolecule([[0, 0, 0], [0, 0, 10]], nil, nil, nil, nil, nil, 11)
    end

    assert_equal [-1.0, -1.0, -1.0, 1.0, 11], cutoffs
  end

  def test_drawcylindermesh_skips_empty_batches
    draw = ->(*) { flunk 'The native cylinder renderer received an empty batch' }
    with_ffi_stub(:gr3_drawcylindermesh, draw) do
      assert_nil GR3.drawcylindermesh(0, [], [], [], [], [])
      assert_nil GR3.gr3_drawcylindermesh(0, [], [], [], [], [])
    end
  end

  def test_drawmolecule_sets_positive_camera_planes_for_z_aligned_positions
    [[[0, 0, 0]], [[0, 0, -1], [0, 0, 1]]].each do |positions|
      assert_nil GR3.drawmolecule(positions)
      _, near, far = GR3.getcameraprojectionparameters
      assert_operator near, :>, 0
      assert_operator far, :>, near
    end
  end

  def test_drawmolecule_frames_all_atoms_at_the_requested_camera_angle
    cases = [
      [[[0, 0, -10], [0, 0, 10]], 90, 90],
      [[[0, 0, 0], [0, 1, 0], [0, 0, 60]], 0, 0]
    ]
    with_ffi_stub(:gr3_drawmolecule, ->(*) {}) do
      cases.each do |positions, rotation, tilt|
        radii = [1.0] * positions.length
        GR3.drawmolecule(positions, nil, radii, nil, nil, nil, nil, true, rotation, tilt)
        fov, near, far = GR3.getcameraprojectionparameters
        half_fov = fov * Math::PI / 360
        view = GR3.getviewmatrix

        positions.zip(radii).each do |(x, y, z), radius|
          horizontal, vertical, camera_z = 3.times.map do |axis|
            view[axis] * x + view[4 + axis] * y + view[8 + axis] * z + view[12 + axis]
          end
          depth = -camera_z
          assert_operator depth - radius, :>=, near
          assert_operator depth + radius, :<=, far
          [horizontal.abs, vertical.abs].each do |extent|
            assert_operator extent * Math.cos(half_fov) + radius, :<=, depth * Math.sin(half_fov)
          end
        end
      end
    end
  end

  def test_drawspins_counts_vectors_in_flat_nested_and_numo_arrays
    positions = [[-1, 0, 0], [1, 0, 0]]
    directions = [[0, 0, 1], [0, 0, 1]]
    counts = []
    draw = ->(n, p, d, c, *) { counts << [n, p.bytesize, d.bytesize, c.bytesize] }

    with_ffi_stub(:gr3_drawspins, draw) do
      GR3.drawspins(positions, directions)
      GR3.drawspins(positions.flatten, directions.flatten)
      GR3.drawspins(Numo::SFloat.cast(positions), Numo::SFloat.cast(directions))
      GR3.drawmolecule(positions, nil, nil, directions, nil, nil, nil, false)
    end

    assert_equal [[2, 24, 24, 24]] * 4, counts
    assert_raise(ArgumentError) { GR3.drawspins([0, 0], [0, 0, 1]) }
    assert_raise(ArgumentError) { GR3.drawspins(positions, [0, 0, 1]) }
    assert_raise(ArgumentError) { GR3.drawspins(positions, directions, [1, 1, 1]) }
    assert_nil GR3.drawspins(positions, directions)
  end

  def test_slice_preprocessing_defaults
    values = GR3.send(:_preprocess_createslicemesh, voxel_grid, nil, nil)
    converted, nx, ny, nz, stride_x, stride_y, stride_z, *geometry = values

    assert_kind_of Numo::UInt16, converted
    assert_equal [2, 2, 2], [nx, ny, nz]
    assert_equal [4, 2, 1], [stride_x, stride_y, stride_z]
    assert_equal [2.0, 2.0, 2.0, -1.0, -1.0, -1.0], geometry
  end

  def test_slice_preprocessing_derives_offset_or_step
    with_step = GR3.send(:_preprocess_createslicemesh, voxel_grid, [1.0, 2.0, 3.0], nil)
    assert_equal [-0.5, -1.0, -1.5], with_step.last(3)

    with_offset = GR3.send(:_preprocess_createslicemesh, voxel_grid, nil, [-1.0, -2.0, -3.0])
    assert_equal [2.0, 4.0, 6.0], with_offset[7, 3]
  end

  def test_slice_preprocessing_keeps_geometry_finite_for_a_singleton_axis
    grid = Numo::UInt16.zeros(1, 2, 3)
    values = GR3.send(:_preprocess_createslicemesh, grid, nil, nil)
    assert_equal [0.0, 2.0, 1.0, 0.0, -1.0, -1.0], values.last(6)

    values = GR3.send(:_preprocess_createslicemesh, grid, nil, Numo::DFloat[-2, -1, -1])
    assert_equal [0.0, 2.0, 1.0, -2.0, -1.0, -1.0], values.last(6)

    mesh = GR3.createxslicemesh(grid)
    assert_kind_of Integer, mesh
  ensure
    GR3.deletemesh(mesh) if mesh
  end

  def test_slice_preprocessing_requires_a_nonempty_three_dimensional_grid
    [[2, 2], [2, 2, 2, 2], [0, 2, 2]].each do |shape|
      assert_raise(ArgumentError) do
        GR3.send(:_preprocess_createslicemesh, Numo::UInt16.zeros(*shape), nil, nil)
      end
    end
  end

  def test_slice_preprocessing_scales_float_values_without_mutating_the_grid
    grid = Numo::DFloat[[[-0.5, 0.5], [1, 2]], [[0, 0.25], [0.75, 1]]]
    original = grid.to_a
    converted = GR3.send(:_preprocess_createslicemesh, grid, nil, nil).first

    assert_equal original, grid.to_a
    assert_equal [[[0, 32_767], [65_535, 65_535]], [[0, 16_383], [49_151, 65_535]]], converted.to_a
  end

  def test_slice_preprocessing_clamps_negative_integer_values
    grid = Numo::Int8[[[-128, -1], [0, 127]], [[-128, -1], [0, 127]]]
    converted = GR3.send(:_preprocess_createslicemesh, grid, nil, nil).first

    assert_equal [[[0, 0], [0, 65_535]], [[0, 0], [0, 65_535]]], converted.to_a
  end

  private

  def with_ffi_stub(name, replacement)
    singleton = GR3::FFI.singleton_class
    original = singleton.instance_method(name)
    singleton.remove_method(name)
    singleton.define_method(name) { |*args| replacement.call(*args) }
    yield
  ensure
    singleton.remove_method(name)
    singleton.define_method(name, original)
  end

  def triangle_vertices
    [0, 0, 0, 1, 0, 0, 0, 1, 0]
  end

  def triangle_normals
    [0, 0, 1] * 3
  end

  def triangle_colors
    [1, 1, 1] * 3
  end

  def voxel_grid
    Numo::UInt8[[[0, 0], [0, 0]], [[255, 255], [255, 255]]]
  end
end
