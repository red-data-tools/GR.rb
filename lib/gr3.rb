# frozen_string_literal: true

# OverView of GR.rb
#
#  +--------------------+  +--------------------+
#  | GR module          |  | GR3 module         |
#  | +----------------+ |  | +----------------+ |
#  | | GR::FFI        | |  | | GR3::FFI       | |
#  | | +   libGR.so   | |  | | +    libGR3.so | |
#  | +----------------+ |  | +----------------+ |
#  |   | define_method  |  |   | define_method  |
#  | +----------------+ |  | +----------------+ |
#  | | | GR::GRBase   | |  | | | GR3::GR3Base | |
#  | | v  (Pri^ate)   | |  | | v  (Pri^ate)   | |
#  | +++--------------+ |  | +++--------------+ |
#  |  | Extend          |  |  | Extend          |
#  |  v                 |  |  v       +-------+ |
#  |      +-----------+ |  |          | Check | |
#  |      | GR::Plot  | |  |       <--+ Error | |
#  |      +-----------+ |  |          +-------+ |
#  +--------------------+  +----------+---------+
#            ^                        ^
#            |  +------------------+  |
#     Extend |  | GRCommons module |  | Extend
#            |  | +--------------+ |  |
#            |  | |    Fiddley   | |  |
#            |  | +--------------+ |  |
#            |  | +--------------+ |  |
#            +----+ CommonUtils  +----+
#            |  | +--------------+ |  |
#            |  | +--------------+ |  |
#            +----+    Version   +----+
#            |  | +--------------+ |
#            |  | +--------------+ |
#            +----+JupyterSupport| |
#               | +--------------+ |
#               +------------------+
#
# (You can edit the above AA diagram with http://asciiflow.com/)
#
# Fiddley is Ruby-FFI compatible API layer for Fiddle.
#
# @note
#   Why not GR::GR3?
#   * kojix2 did not want to force gr3 to be loaded when gr is loaded.
#   * kojix2 did not want to write `GR3 = GR::GR3` or something.
#   * This is a opinion of kojix2 and may be changed by future maintainers.
#
# This is a procedural interface to the GR3 in GR plotting library,
# https://github.com/sciapp/gr
module GR3
  class Error < StandardError; end

  class NotFoundError < Error; end

  class << self
    attr_accessor :ffi_lib
  end

  require_relative 'gr_commons/gr_commons'

  # Platforms |  path
  # Windows   |  bin/libGR3.dll
  # MacOSX    |  lib/libGR3.dylib ( <= v0.53.0 .so)
  # Ubuntu    |  lib/libGR3.so
  # On Windows + RubyInstaller,
  # the environment variable GKS_FONTPATH will be set.
  GRCommons::GRLib.load_library(self, pkg_name: 'gr3', not_found_error: NotFoundError)

  require_relative 'gr3/version'
  require_relative 'gr3/ffi'
  require_relative 'gr3/gr3base'

  # `inquiry` methods etc. are defined here.
  extend GRCommons::GRCommonUtils

  # `float` is the default type in GR3.
  # GR3Base packs Ruby arrays and Numo arrays into native buffers.
  extend GR3Base

  # This module is for adding error checking to all methods in GR3.
  module CheckError
    def geterror
      line = GRCommons::Fiddley::MemoryPointer.new(:int)
      file = GRCommons::Fiddley::MemoryPointer.new(:pointer)
      e = super(1, line, file)
      return [0, nil, nil] if e == 0

      line = line.read_int
      # to_ptr: Fiddley::MemoryPointer -> Fiddle::Pointer
      file = file.to_ptr.ptr.to_s
      [e, line, file]
    end

    FFI.ffi_methods.each do |method|
      method_name = method.to_s.sub(/^gr3_/, '')
      next if method_name == 'geterror'

      define_method(method_name) do |*args|
        values = super(*args)
        e, line, file = geterror
        if e != 0
          mesg = FFI.gr3_geterrorstring(e)
          raise "GR3 error #{file} #{line} #{mesg}"
        end
        values
      end
    end
  end
  extend CheckError

  class << self
    # This method initializes the gr3 context.
    #
    # @param attributes [Array, NArray, Fiddle::Pointer, nil] initialization attributes
    # @return [Integer]
    def init(attributes)
      super(pack_init_attributes(attributes))
    end

    def gr3_init(attributes)
      super(pack_init_attributes(attributes))
    end

    # @!method free

    # This function terminates the gr3 context.
    #
    # After calling this function, gr3 is in the same state as when it was first
    # loaded, except for context-independent variables, i.e. the logging callback.
    #
    # @!method terminate

    # @note This method is defined in the CheckError module.
    #
    # This function returns information on the most recent GR3 error.
    #
    # @return [Integer]
    #
    # @!method geterror

    # This function allows the user to find out how his commands are rendered.
    #
    # If gr3 is initialized, a string in the format:
    # `"gr3 - " + window toolkit + " - " + framebuffer extension + " - "
    # + OpenGL version + " - " + OpenGL renderer string`.
    # For example
    # `"gr3 - GLX - GL_ARB_framebuffer_object - 2.1 Mesa 7.10.2 - Software Rasterizer"`
    # might be returned on a Linux system (using GLX) with an available
    # GL_ARB_framebuffer_object implementation.
    # If gr3 is not initialized `"Not initialized"` is returned.
    #
    # @return [String]
    #
    def getrenderpathstring(*)
      super.to_s
    end

    # This function returns a string representation of a given error code.
    #
    # @return [String]
    #
    def geterrorstring(*)
      super.to_s
    end

    # This function clears the draw list.
    #
    # @return [Integer]
    #
    # @!method clear

    # Use the currently bound framebuffer as the framebuffer used for drawing to
    # OpenGL (using gr3.drawimage).
    # This function is only needed when you do not want to render to 0, the
    # default framebuffer.
    #
    # @!method usecurrentframebuffer

    # Set the framebuffer used for drawing to OpenGL (using gr3.drawimage).
    #
    # This function is only needed when you do not want to render to 0, the
    # default framebuffer.
    #
    # @!method useframebuffer

    # Set rendering quality
    #
    # @param quality [Integer] The rendering quality to set
    #
    # @return [Integer]
    #
    # @!method setquality(quality)

    # Read the rendered image as interleaved pixel components.
    #
    # @param width [Integer] Positive image width in pixels
    # @param height [Integer] Positive image height in pixels
    # @param use_alpha [Boolean] Include the alpha component for each pixel
    # @return [Array<Integer>] RGB or RGBA components from 0 to 255
    def getimage(width, height, use_alpha = true)
      unless width.is_a?(Integer) && width.positive? && height.is_a?(Integer) && height.positive?
        raise ArgumentError, 'Expected positive integer image dimensions'
      end

      # GR3's software renderer always writes four channels per pixel.
      pixels = inquiry(uint8: width * height * 4) do |bitmap|
        super(width, height, 1, bitmap)
      end
      return pixels if use_alpha

      pixels.each_slice(4).flat_map { |red, green, blue| [red, green, blue] }
    end

    # @return [Integer]
    # @!method export

    # @return [Integer]
    # @!method drawimage

    # This function creates a mesh from vertex position, normal and color data.
    #
    # Pass only native buffers that GR3 can free to transfer ownership.
    # When all inputs are Ruby buffers, GR3 copies the data.
    #
    # @return [Integer]
    def createmesh_nocopy(n, vertices, normals, colors)
      vertices, normals, colors = resolve_mesh_buffers(vertices, normals, colors)
      if ruby_mesh_buffers?(vertices, normals, colors)
        return createmesh(n, vertices, normals, colors)
      end

      inquiry_int do |mesh|
        super(mesh, n, vertices, normals, colors)
      end
    end

    def gr3_createmesh_nocopy(mesh, n, vertices, normals, colors)
      vertices, normals, colors = resolve_mesh_buffers(vertices, normals, colors)
      if ruby_mesh_buffers?(vertices, normals, colors)
        return gr3_createmesh(mesh, n, vertices, normals, colors)
      end

      super(mesh, n, vertices, normals, colors)
    end

    # This function creates a int from vertex position, normal and color data.
    # Returns a mesh.
    #
    # @param n        [Integer]       the number of vertices in the mesh
    # @param vertices [Array, NArray] the vertex positions
    # @param normals  [Array, NArray] the vertex normals
    # @param colors   [Array, NArray] the vertex colors, they should be
    #   white (1,1,1) if you want to change the color for each drawn mesh
    #
    # @return [Integer]
    #
    def createmesh(n, vertices, normals, colors)
      inquiry_int do |mesh|
        super(mesh, n, vertices, normals, colors)
      end
    end

    # This function creates a mesh from vertex position, normal and color data.
    #
    # Pass only native buffers that GR3 can free to transfer ownership.
    # When all inputs are Ruby buffers, GR3 copies the data.
    #
    # @return [Integer]
    def createindexedmesh_nocopy(num_vertices, vertices, normals, colors, num_indices, indices)
      vertices, normals, colors, indices = resolve_mesh_buffers(vertices, normals, colors, indices)
      if ruby_mesh_buffers?(vertices, normals, colors, indices)
        return createindexedmesh(num_vertices, vertices, normals, colors, num_indices, indices)
      end

      inquiry_int do |mesh|
        super(mesh, num_vertices, vertices, normals, colors, num_indices, indices)
      end
    end

    def gr3_createindexedmesh_nocopy(mesh, num_vertices, vertices, normals, colors, num_indices, indices)
      vertices, normals, colors, indices = resolve_mesh_buffers(vertices, normals, colors, indices)
      if ruby_mesh_buffers?(vertices, normals, colors, indices)
        return gr3_createindexedmesh(mesh, num_vertices, vertices, normals, colors, num_indices, indices)
      end

      super(mesh, num_vertices, vertices, normals, colors, num_indices, indices)
    end

    # This function creates an indexed mesh from vertex information (position,
    # normal and color) and triangle information (indices).
    # Returns a mesh.
    #
    # @param num_vertices [Integer]       the number of vertices in the mesh
    # @param vertices     [Array, NArray] the vertex positions
    # @param normals      [Array, NArray] the vertex normals
    # @param colors       [Array, NArray] the vertex colors, they should be
    #                                     white (1,1,1) if you want to change
    #                                     the color for each drawn mesh
    # @param num_indices  [Integer]       the number of indices in the mesh
    #                                     (three times the number of triangles)
    # @param indices      [Array, NArray] the index array (vertex indices for
    #                                     each triangle)
    #
    # @return [Integer]
    #
    def createindexedmesh(num_vertices, vertices, normals, colors, num_indices, indices)
      inquiry_int do |mesh|
        super(mesh, num_vertices, vertices, normals, colors, num_indices, indices)
      end
    end

    # This function adds a mesh to the draw list, so it will be drawn when the
    # user calls getpixmap. The given data stays owned by the user, a copy will
    # be saved in the draw list and the mesh reference counter will be increased.
    #
    # This function does not return an error code, because of its asynchronous
    # nature. If gr3_getpixmap_() returns a GR3_ERROR_OPENGL_ERR, this might be
    # caused by this function saving unusable data into the draw list.
    #
    # @param mesh       [Integer]       The mesh to be drawn
    # @param n          [Integer]       The number of meshes to be drawn
    # @param positions  [Array, NArray] The positions where the meshes should be drawn
    # @param directions [Array, NArray] The forward directions the meshes should be facing at
    # @param ups        [Array, NArray] The up directions
    # @param colors     [Array, NArray] The colors the meshes should be drawn in,
    #                                   it will be multiplied with each vertex color
    # @param scales     [Array, NArray] The scaling factors
    #
    # @!method drawmesh(mesh, n, positions, directions, ups, colors, scales)

    # This function marks a mesh for deletion and removes the user’s reference
    # from the mesh’s reference counter, so a user must not use the mesh after
    # calling this function.
    #
    # @param mesh [Integer] The mesh that should be marked for deletion
    #
    # @!method deletemesh(mesh)

    # This function sets the view matrix by getting the position of the camera,
    # the position of the center of focus and the direction which should point up.
    # This function takes effect when the next image is created. Therefore if
    # you want to take pictures of the same data from different perspectives,
    # you can call and gr3_cameralookat(), gr3_getpixmap_(), gr3_cameralookat(),
    # gr3_getpixmap_(), … without calling gr3_clear() and gr3_drawmesh() again.
    #
    # @param  camera_x [Numeric] The x-coordinate of the camera
    # @param  camera_y [Numeric] The y-coordinate of the camera
    # @param  camera_z [Numeric] The z-coordinate of the camera
    # @param  center_x [Numeric] The x-coordinate of the center of focus
    # @param  center_y [Numeric] The y-coordinate of the center of focus
    # @param  center_z [Numeric] The z-coordinate of the center of focus
    # @param  up_x     [Numeric] The x-component of the up direction
    # @param  up_y     [Numeric] The y-component of the up direction
    # @param  up_z     [Numeric] The z-component of the up direction
    #
    # @!method cameralookat(camera_x, camera_y, camera_z, center_x, center_y, center_z, up_x, up_y, up_z)

    # This function sets the projection parameters.
    # This function takes effect when the next image is created.
    #
    # The ratio between zFar and zNear influences the precision of the depth
    # buffer, the greater (zFar/zNear), the more likely are errors. So you should
    # try to keep both values as close to each other as possible while making
    # sure everything you want to be visible, is visible.
    #
    # @param vertical_field_of_view [Numeric]
    #   This parameter is the vertical field of view in degrees.
    #   It must be greater than 0 and less than 180.
    # @param zNear [Numeric] The distance to the near clipping plane.
    # @param zFar  [Numeric] The distance to the far clipping plane.
    #
    # @return [Integer]
    #
    # @!method setcameraprojectionparameters(vertical_field_of_view, zNear, zFar)

    # Get the projection parameters.
    #
    # @return [Array<Float>] Vertical field of view in degrees, near clipping
    #   distance, and far clipping distance, in that order.
    #
    def getcameraprojectionparameters
      inquiry %i[float float float] do |vfov, znear, zfar|
        super(vfov, znear, zfar)
      end
    end

    # This function sets the direction of light. If it is called with (0, 0, 0),
    # the light is always pointing into the same direction as the camera.
    #
    # @param x [Numeric] The x-component of the light's direction
    # @param y [Numeric] The y-component of the light's direction
    # @param z [Numeric] The z-component of the light's direction
    #
    # @!method setlightdirection(x, y, z)

    # This function sets the background color.
    # @!method setbackgroundcolor

    # @return [Integer]
    # @!method createheightmapmesh

    # @!method drawheightmap

    # This function allows drawing a cylinder without requiring a mesh.
    # @!method drawconemesh

    # This function allows drawing a cylinder without requiring a mesh.
    def drawcylindermesh(n, positions, directions, colors, radii, lengths)
      return if 0.eql?(n)

      super
    end

    def gr3_drawcylindermesh(n, positions, directions, colors, radii, lengths)
      return if 0.eql?(n)

      super
    end

    # This function allows drawing a sphere without requiring a mesh.
    # @!method drawspheremesh

    # @!method drawcubemesh

    # @!method setobjectid

    # @return [Integer]
    def selectid(x, y, width, height)
      inquiry_int do |selection_id|
        super(x, y, width, height, selection_id)
      end
    end

    # @return [Array<Float>] The 4x4 view matrix, flattened in column-major order
    def getviewmatrix
      inquiry(float: 16) do |matrix|
        super(matrix)
      end
    end

    # @param m [Array, NArray] the 4x4 column major view matrix
    # @!method setviewmatrix(m)

    # @return [Integer]
    #   the current projection type: GR3_PROJECTION_PERSPECTIVE or GR3_PROJECTION_PARALLEL
    # @!method getprojectiontype

    # @param type [Integer]
    #   the new projection type: GR3_PROJECTION_PERSPECTIVE,
    #   GR3_PROJECTION_PARALLEL or GR3_PROJECTION_ORTHOGRAPHIC
    # @!method setprojectiontype(type)

    # This function creates an isosurface from voxel data using the
    # marching cubes algorithm.
    # Returns a mesh.
    #
    # @param grid     [Array, NArray] 3D voxel grid
    #   Ruby grids use either unsigned 16-bit integers or real values normalized to 0–1.
    # @param step     [Array, NArray] voxel sizes in each direction
    # @param offset   [Array, NArray] coordinate origin in each direction
    # @param isolevel [Integer]       isovalue at which the surface will be created
    #
    # @return [Integer]
    #
    def createisosurfacemesh(grid, step, offset, isolevel)
      voxels, *geometry = _preprocess_createslicemesh(grid, step, offset)
      inquiry_int do |mesh|
        super(mesh, voxels, isolevel, *geometry)
      end
    end

    # Create a mesh of a surface plot similar to gr_surface.
    # Uses the current colormap. To apply changes of the colormap
    # a new mesh has to be created.
    #
    # @param nx       [Integer] number of points in x-direction
    # @param ny       [Integer] number of points in y-direction
    # @param x  [Array, NArray] an array containing the x-coordinates
    # @param y  [Array, NArray] an array containing the y-coordinates
    # @param z  [Array, NArray] an array of length nx * ny containing the z-coordinates
    # @param option [Integer] option for the surface mesh; the GR3_SURFACE constants can be combined with bitwise or. See the table below.
    #  * 0  : GR3_SURFACE_DEFAULT
    #    *    default behavior
    #  * 1  : GR3_SURFACE_NORMALS
    #    *    interpolate the vertex normals from the gradient
    #  * 2  : GR3_SURFACE_FLAT
    #    *    set all z-coordinates to zero
    #  * 4  : GR3_SURFACE_GRTRANSFORM
    #    *    use gr_inqwindow, gr_inqspace and gr_inqscale to transform the data to NDC coordinates
    #  * 8  : GR3_SURFACE_GRCOLOR
    #    *    color the surface according to the current gr colormap
    #  * 16 : GR3_SURFACE_GRZSHADED
    #    *    like GR3_SURFACE_GRCOLOR, but use the z-value directly as color index
    #
    # @return [Integer]
    def createsurfacemesh(nx, ny, x, y, z, option = 0)
      x, y, z = surface_buffers(nx, ny, x, y, z)
      inquiry_int do |mesh|
        super(mesh, nx, ny, x, y, z, option)
      end
    end

    def gr3_createsurfacemesh(mesh, nx, ny, x, y, z, option)
      super(mesh, nx, ny, *surface_buffers(nx, ny, x, y, z), option)
    end

    # Draw a mesh with the projection of gr. It uses the current
    # projection parameters (rotation, tilt) of gr.
    # This function alters the projection type, the projection parameters,
    # the viewmatrix and the light direction. If necessary, the user has to
    # save them before the call to this function and restore them after
    # the call to gr3_drawimage.
    #
    # @param mesh             [Integer] the mesh to be drawn
    # @param n                [Integer] the number of meshes to be drawn
    # @param positions  [Array, NArray] the positions where the meshes should be drawn
    # @param directions [Array, NArray] the forward directions the meshes should be facing at
    # @param ups        [Array, NArray] the up directions
    # @param colors     [Array, NArray] the colors the meshes should be drawn in,
    #                                   it will be multiplied with each vertex color
    # @param scales     [Array, NArray] the scaling factors
    #
    # @!method drawmesh_grlike(mesh, n, positions, directions, ups, colors, scales)

    # Convenience function for drawing a surfacemesh.
    #
    # @param mesh [Integer] the mesh to be drawn
    #
    # @!method drawsurface(mesh)

    # Create a surface plot with gr3 and draw it with gks as cellarray.
    #
    # @param x      [Array, NArray] an array containing the x-coordinates
    # @param y      [Array, NArray] an array containing the y-coordinates
    # @param z      [Array, NArray] an array of length nx * ny containing the z-coordinates
    # @param option       [Integer] see the option parameter of gr_surface.
    #                OPTION_COLORED_MESH and OPTION_Z_SHADED_MESH are supported.
    #
    def surface(x, y, z, option)
      nx = x.length
      ny = y.length
      super(nx, ny, *surface_buffers(nx, ny, x, y, z), option)
    end

    def gr3_surface(nx, ny, x, y, z, option)
      super(nx, ny, *surface_buffers(nx, ny, x, y, z), option)
    end

    # Draw a tube following a path given by a list of points. The colors and
    # radii arrays specify the color and radius at each point.
    #
    # @param n            [Integer] the number of points given
    # @param points [Array, NArray] the points the tube should go through
    # @param colors [Array, NArray] the color at each point
    # @param radii  [Array, NArray] the desired tube radius at each point
    # @param num_steps    [Integer] the number of steps between each point,
    #                               allowing for a more smooth tube
    # @param num_segments [Integer] the number of segments each ring of the tube
    #                               consists of, e.g. 3 would yield a triangular tube
    #
    # @return [Integer]
    #
    def drawtubemesh(n, points, colors, radii, num_steps = 10, num_segments = 20)
      super(n, points, colors, radii, num_steps, num_segments)
    end

    # Create a mesh object in the shape of a tube following a path given by a
    # list of points. The colors and radii arrays specify the color and radius at
    # each point.
    #
    # @param n            [Integer]       the number of points given
    # @param points       [Array, NArray] the points the tube should go through
    # @param colors       [Array, NArray] the color at each point
    # @param radii        [Array, NArray] the desired tube radius at each point
    # @param num_steps    [Integer]       the number of steps between each point,
    #                                     allowing for a more smooth tube
    # @param num_segments [Integer]       the number of segments each ring of the
    #                                     tube consists of, e.g. 3 would yield a
    #                                     triangular tube
    #
    # @return [Integer]
    def createtubemesh(n, points, colors, radii, num_steps = 10, num_segments = 20)
      inquiry_uint do |mesh| # mesh should be Int?
        super(mesh, n, points, colors, radii, num_steps, num_segments)
      end
    end

    # drawspins
    def drawspins(positions, directions, colors = nil,
                  cone_radius = 0.4, cylinder_radius = 0.2,
                  cone_height = 1.0, cylinder_height = 1.0)
      positions = float(positions)
      directions = float(directions)
      n, remainder = positions.bytesize.divmod(3 * Fiddle::SIZEOF_FLOAT)
      colors = float(colors || Array.new(n * 3, 1.0))
      unless remainder.zero? && directions.bytesize == positions.bytesize && colors.bytesize == positions.bytesize
        raise ArgumentError, 'Expected three position, direction, and color components per spin'
      end
      return if n.zero?

      super(n, positions, directions, colors, cone_radius, cylinder_radius, cone_height, cylinder_height)
    end

    # drawmolecule
    def drawmolecule(positions, colors = nil, radii = nil, spins = nil,
                     bond_radius = nil, bond_color = nil, bond_delta = nil,
                     set_camera = true, rotation = 0, tilt = 0)
      # Should `drawmolecule` take keyword arguments?
      # Setting default values later for now.

      positions = molecule_positions(positions)
      return if positions.empty?

      n = positions.length
      colors = molecule_components(colors || Array.new(3 * n, 1.0), 3 * n, 'color')
      radii = molecule_components(radii || Array.new(n, 0.3), n, 'radius')
      bond_color = molecule_components(bond_color || [0.8, 0.8, 0.8], 3, 'bond color')
      bond_delta ||= 1.0
      bond_radius ||= 0.1

      # GR3's software renderer can hang on an empty cylinder batch. A negative
      # bond cutoff tells GR3 to draw the atoms without submitting that batch.
      bond_delta = -1.0 unless molecule_has_bonds?(positions, bond_delta)
      set_molecule_camera(positions, radii, rotation, tilt) if set_camera

      super(n, positions, colors, radii, bond_radius, bond_color, bond_delta)

      return unless spins

      drawspins(positions, spins, colors)
    end

    # @!method setalphamode

    # @return [Integer]
    def getalphamode
      inquiry_int do |mode|
        super(mode)
      end
    end

    # @!method setlightsources

    # @param max_num_lights [Integer] maximum number of lights to read, or zero to count them
    # @return [Array] light count, positions, and colors
    def getlightsources(max_num_lights = 16)
      return [super(0, nil, nil), [], []] if 0.eql?(max_num_lights)

      positions = GRCommons::Fiddley::MemoryPointer.new(:float, max_num_lights * 3)
      colors = GRCommons::Fiddley::MemoryPointer.new(:float, max_num_lights * 3)
      num_lights = super(max_num_lights, positions, colors)
      # TODO: Return arrays instead of pointers?
      # For now, returning pointers as they might be large?
      # But usually we want ruby objects.
      # Let's convert them to arrays if num_lights > 0
      pos_arr = positions.read_array_of_float(num_lights * 3).each_slice(3).to_a
      col_arr = colors.read_array_of_float(num_lights * 3).each_slice(3).to_a
      [num_lights, pos_arr, col_arr]
    end

    # @!method setlightparameters

    # @return [Array<Float>]
    def getlightparameters
      inquiry %i[float float float float] do |ambient, diffuse, specular, specular_power|
        super(ambient, diffuse, specular, specular_power)
      end
    end

    # @!method setdefaultlightparameters

    # @!method setclipping

    # @return [Array<Float>]
    def getclipping
      inquiry %i[float float float float float float] do |xmin, xmax, ymin, ymax, zmin, zmax|
        super(xmin, xmax, ymin, ymax, zmin, zmax)
      end
    end

    # @!method setsurfaceoption

    # @!method getsurfaceoption
    #   @return [Integer]

    # Draw an isosurface from a cubic voxel grid in x, y, z order.
    # For rectangular grids, create a mesh with {createisosurfacemesh}.
    #
    # @param data [Array, Numo::NArray] Voxel data indexed as `data[x][y][z]`
    #   for Ruby arrays or `data[x, y, z]` for Numo arrays. Each axis needs
    #   at least two samples.
    # @param isovalue [Float] isovalue at which the surface will be created
    # @param color [Array, NArray] the color of the surface
    # @param strides [Array, Numo::NArray, nil] Three positive strides in
    #   voxels within the unpadded grid. Omit for contiguous Ruby array order.
    def isosurface(data, isovalue = 0.5, color = nil, strides = nil)
      shape = grid_shape(data, 3)
      validate_isosurface_dimensions(shape)
      color ||= [1.0, 1.0, 1.0]
      data, color, strides = isosurface_buffers(shape.first, data, color, strides)
      super(*shape, data, isovalue, color, strides)
    end

    def gr3_isosurface(nx, ny, nz, data, isovalue, color, strides)
      validate_isosurface_dimensions([nx, ny, nz])
      data, color, strides = isosurface_buffers(nx, data, color, strides)
      super(nx, ny, nz, data, isovalue, color, strides)
    end

    # Create slice meshes using the current GR colormap. By default, create
    # all three center slices. To select individual planes, pass the position
    # for each requested plane. The caller releases each mesh with {deletemesh}.
    #
    # @overload createslicemeshes(grid, x: nil, y: nil, z: nil, step: nil, offset: nil)
    #   @param grid [Array, Numo::NArray] Three-dimensional voxel grid in x, y, z order
    #   @param x [Numeric, nil] Position in the x direction of the yz slice (0 to 1)
    #   @param y [Numeric, nil] Position in the y direction of the xz slice (0 to 1)
    #   @param z [Numeric, nil] Position in the z direction of the xy slice (0 to 1)
    #   @param step [Array, Numo::NArray, nil] Voxel sizes in each direction
    #   @param offset [Array, Numo::NArray, nil] Coordinate origin in each direction
    #   @return [Array<Integer, nil>] Mesh handles in x, y, z order, with nil for omitted planes
    def createslicemeshes(grid, legacy_x = nil, legacy_y = nil, legacy_z = nil, legacy_step = nil, legacy_offset = nil,
                          x: legacy_x, y: legacy_y, z: legacy_z, step: legacy_step, offset: legacy_offset)
      if [x, y, z].all?(&:nil?)
        x = 0.5
        y = 0.5
        z = 0.5
      end
      mesh_x = (createxslicemesh(grid, x, step, offset) if x)
      mesh_y = (createyslicemesh(grid, y, step, offset) if y)
      mesh_z = (createzslicemesh(grid, z, step, offset) if z)
      [mesh_x, mesh_y, mesh_z]
    rescue StandardError
      [mesh_x, mesh_y, mesh_z].compact.each { |mesh| deletemesh(mesh) }
      raise
    end

    # Creates a meshes for a slices through the yz-plane of the given data,
    # using the current GR colormap. Use the x parameter to set the position of
    # the yz-slice.
    # Returns a mesh for the yz-slice.
    #
    # @param grid   [Array, NArray] 3D voxel grid
    # @param x      [Numeric]       the position of the slice through the yz-plane (0 to 1)
    # @param step   [Array, NArray] voxel sizes in each direction
    # @param offset [Array, NArray] coordinate origin in each direction
    def createxslicemesh(grid, x = 0.5, legacy_step = nil, legacy_offset = nil, step: legacy_step, offset: legacy_offset)
      voxels, *geometry = _preprocess_createslicemesh(grid, step, offset)
      index = (x.clamp(0, 1) * geometry[0]).floor
      inquiry_int do |mesh|
        super(mesh, voxels, index, *geometry)
      end
    end

    # Creates a meshes for a slices through the xz-plane of the given data,
    # using the current GR colormap. Use the y parameter to set the position of
    # the xz-slice.
    # Returns a mesh for the xz-slice.
    #
    # @param grid   [Array, NArray] 3D voxel grid
    # @param y      [Numeric]       the position of the slice through the xz-plane (0 to 1)
    # @param step   [Array, NArray] voxel sizes in each direction
    # @param offset [Array, NArray] coordinate origin in each direction
    #
    def createyslicemesh(grid, y = 0.5, legacy_step = nil, legacy_offset = nil, step: legacy_step, offset: legacy_offset)
      voxels, *geometry = _preprocess_createslicemesh(grid, step, offset)
      index = (y.clamp(0, 1) * geometry[1]).floor
      inquiry_int do |mesh|
        super(mesh, voxels, index, *geometry)
      end
    end

    # Creates a meshes for a slices through the xy-plane of the given data,
    # using the current GR colormap. Use the z parameter to set the position of
    # the xy-slice.
    # Returns a mesh for the xy-slice.
    #
    # @param grid   [Array, NArray] 3D voxel grid
    # @param z      [Numeric]       the position of the slice through the xz-plane (0 to 1)
    # @param step   [Array, NArray] voxel sizes in each direction
    # @param offset [Array, NArray] coordinate origin in each direction
    #
    def createzslicemesh(grid, z = 0.5, legacy_step = nil, legacy_offset = nil, step: legacy_step, offset: legacy_offset)
      voxels, *geometry = _preprocess_createslicemesh(grid, step, offset)
      index = (z.clamp(0, 1) * geometry[2]).floor
      inquiry_int do |mesh|
        super(mesh, voxels, index, *geometry)
      end
    end

    # Draw a yz-slice through the given data, using the current GR colormap.
    #
    # @param grid      [Array, NArray] 3D voxel grid
    # @param x         [Numeric]       the position of the slice through the yz-plane (0 to 1)
    # @param step      [Array, NArray] voxel sizes in each direction
    # @param offset    [Array, NArray] coordinate origin in each direction
    # @param position  [Array, NArray] the positions where the meshes should be drawn
    # @param direction [Array, NArray] the forward directions the meshes should be facing at
    # @param up        [Array, NArray] the up directions
    # @param color     [Array, NArray] the colors the meshes should be drawn in,
    #                                  it will be multiplied with each vertex color
    # @param scale     [Array, NArray] the scaling factors
    #
    def drawxslicemesh(grid, x = 0.5, legacy_step = nil, legacy_offset = nil,
                       legacy_position = [0, 0, 0], legacy_direction = [0, 0, 1], legacy_up = [0, 1, 0],
                       legacy_color = [1, 1, 1], legacy_scale = [1, 1, 1],
                       step: legacy_step, offset: legacy_offset, position: legacy_position, direction: legacy_direction,
                       up: legacy_up, color: legacy_color, scale: legacy_scale)
      draw_slice_mesh(position, direction, up, color, scale) do
        createxslicemesh(grid, x, step, offset)
      end
    end

    # Draw a xz-slice through the given data, using the current GR colormap.
    #
    # @param grid      [Array, NArray] 3D voxel grid
    # @param y         [Numeric]       the position of the slice through the xz-plane (0 to 1)
    # @param step      [Array, NArray] voxel sizes in each direction
    # @param offset    [Array, NArray] coordinate origin in each direction
    # @param position  [Array, NArray] the positions where the meshes should be drawn
    # @param direction [Array, NArray] the forward directions the meshes should be facing at
    # @param up        [Array, NArray] the up directions
    # @param color     [Array, NArray] the colors the meshes should be drawn in,
    #                                  it will be multiplied with each vertex color
    # @param scale     [Array, NArray] the scaling factors
    #
    def drawyslicemesh(grid, y = 0.5, legacy_step = nil, legacy_offset = nil,
                       legacy_position = [0, 0, 0], legacy_direction = [0, 0, 1], legacy_up = [0, 1, 0],
                       legacy_color = [1, 1, 1], legacy_scale = [1, 1, 1],
                       step: legacy_step, offset: legacy_offset, position: legacy_position, direction: legacy_direction,
                       up: legacy_up, color: legacy_color, scale: legacy_scale)
      draw_slice_mesh(position, direction, up, color, scale) do
        createyslicemesh(grid, y, step, offset)
      end
    end

    # Draw a xy-slice through the given data, using the current GR colormap.
    #
    # @param grid      [Array, NArray] 3D voxel grid
    # @param z         [Numeric]       the position of the slice through the xy-plane (0 to 1)
    # @param step      [Array, NArray] voxel sizes in each direction
    # @param offset    [Array, NArray] coordinate origin in each direction
    # @param position  [Array, NArray] the positions where the meshes should be drawn
    # @param direction [Array, NArray] the forward directions the meshes should be facing at
    # @param up        [Array, NArray] the up directions
    # @param color     [Array, NArray] the colors the meshes should be drawn in,
    #                                  it will be multiplied with each vertex color
    # @param scale     [Array, NArray] the scaling factors
    #
    def drawzslicemesh(grid, z = 0.5, legacy_step = nil, legacy_offset = nil,
                       legacy_position = [0, 0, 0], legacy_direction = [0, 0, 1], legacy_up = [0, 1, 0],
                       legacy_color = [1, 1, 1], legacy_scale = [1, 1, 1],
                       step: legacy_step, offset: legacy_offset, position: legacy_position, direction: legacy_direction,
                       up: legacy_up, color: legacy_color, scale: legacy_scale)
      draw_slice_mesh(position, direction, up, color, scale) do
        createzslicemesh(grid, z, step, offset)
      end
    end

    # Draw slices using the current GR colormap. The default is one center
    # slice per axis. To draw only selected planes, pass their positions as
    # keyword arguments. Drawing manages the temporary mesh handles.
    #
    # @example Draw only the xy slice, halfway along the z axis
    #   voxels = [[[0, 1], [1, 0]], [[1, 0], [0, 1]]]
    #   GR3.drawslicemeshes(voxels, z: 0.5)
    #
    # @overload drawslicemeshes(grid, x: nil, y: nil, z: nil, **options)
    #   @param grid [Array, Numo::NArray] Three-dimensional voxel grid in x, y, z order
    #   @param x [Numeric, nil] Position in the x direction of the yz slice (0 to 1)
    #   @param y [Numeric, nil] Position in the y direction of the xz slice (0 to 1)
    #   @param z [Numeric, nil] Position in the z direction of the xy slice (0 to 1)
    #   @param options [Hash] Mesh rendering options
    #   @option options [Array, Numo::NArray, nil] :step Voxel sizes in each direction
    #   @option options [Array, Numo::NArray, nil] :offset Coordinate origin in each direction
    #   @option options [Array, Numo::NArray] :position Position of the meshes
    #   @option options [Array, Numo::NArray] :direction Forward direction of the meshes
    #   @option options [Array, Numo::NArray] :up Up direction of the meshes
    #   @option options [Array, Numo::NArray] :color Color components multiplied by each vertex color
    #   @option options [Array, Numo::NArray] :scale Scaling factors in each direction
    def drawslicemeshes(grid, legacy_x = nil, legacy_y = nil, legacy_z = nil, legacy_step = nil, legacy_offset = nil,
                        legacy_position = [0, 0, 0], legacy_direction = [0, 0, 1], legacy_up = [0, 1, 0],
                        legacy_color = [1, 1, 1], legacy_scale = [1, 1, 1],
                        x: legacy_x, y: legacy_y, z: legacy_z, step: legacy_step, offset: legacy_offset,
                        position: legacy_position, direction: legacy_direction, up: legacy_up,
                        color: legacy_color, scale: legacy_scale)
      color = slice_draw_color(color)
      meshes = createslicemeshes(grid, x: x, y: y, z: z, step: step, offset: offset)
      meshes.each { |mesh| drawmesh(mesh, 1, position, direction, up, color, scale) if mesh }
    ensure
      meshes&.compact&.each { |mesh| deletemesh(mesh) }
    end

    # Draw a three-dimensional volume with axes in x, y, z order.
    #
    # @param data [Array, Numo::NArray] Voxel data indexed as `data[x][y][z]`
    #   for Ruby arrays or `data[x, y, z]` for Numo arrays.
    # @param algorithm [Integer] One of VOLUME_EMISSION, VOLUME_ABSORPTION, or VOLUME_MIP
    # @return [Array<Float>] the minimum and maximum intensity used for the colormap
    def volume(data, algorithm)
      shape = grid_shape(data, 3)
      raise ArgumentError, 'Expected a nonempty three-dimensional volume' unless shape
      unless [VOLUME_EMISSION, VOLUME_ABSORPTION, VOLUME_MIP].include?(algorithm)
        raise ArgumentError, 'Unknown volume rendering algorithm'
      end

      data = volume_data_in_native_order(data, shape)
      inquiry %i[double double] do |dmin, dmax|
        dmin.write_double(-1)
        dmax.write_double(-1)
        super(*shape, data, algorithm, dmin, dmax)
      end
    end

    private

    def volume_data_in_native_order(data, shape)
      # GR reads consecutive samples along x. Ruby and Numo normally pack the last axis first.
      return data.to_host.transpose(2, 1, 0) if narray?(data)

      _, ny, nz = shape
      Array.new(nz) do |z|
        Array.new(ny) { |y| data.map { |plane| plane[y][z] } }
      end
    end

    def grid_shape(data, dimensions)
      if narray?(data)
        return data.shape if data.ndim == dimensions && !data.empty?

        return
      end

      entry = data
      shape = Array.new(dimensions) do
        return unless entry.is_a?(Array) && !entry.empty?

        length = entry.length
        entry = entry.first
        length
      end
      shape if grid_shape_matches?(data, shape, 0)
    end

    def grid_shape_matches?(entry, shape, axis)
      return !entry.is_a?(Array) && !narray?(entry) if axis == shape.length

      entry.is_a?(Array) && entry.length == shape[axis] &&
        entry.all? { |child| grid_shape_matches?(child, shape, axis + 1) }
    end

    def surface_buffers(nx, ny, x, y, z)
      unless [nx, ny].all? { |size| size.is_a?(Integer) && size.positive? }
        raise ArgumentError, 'Expected positive integer surface dimensions'
      end

      [pack_float_buffer(x, nx, 'x'), pack_float_buffer(y, ny, 'y'), pack_float_buffer(z, nx * ny, 'z')]
    end

    def pack_float_buffer(buffer, count, name)
      if buffer.is_a?(Array) || narray?(buffer)
        buffer = float(buffer)
      elsif buffer.respond_to?(:to_gr)
        buffer = buffer.to_gr
      end

      if buffer.is_a?(String) && buffer.bytesize < count * Fiddle::SIZEOF_FLOAT
        raise ArgumentError, "#{name} must have at least #{count} elements"
      end

      buffer
    end

    def pack_init_attributes(attributes)
      return attributes unless attributes.is_a?(Array) || narray?(attributes)

      packed = GRCommons::GRCommonUtils.checked_int(attributes)
      packed.unpack('l*').each_slice(2) do |attribute, value|
        return packed if attribute == IA_END_OF_LIST
        raise ArgumentError, "Missing value for GR3 initialization attribute #{attribute}" if value.nil?
      end
      packed + [IA_END_OF_LIST].pack('l')
    end

    def molecule_positions(positions)
      error = 'Expected three position components per atom'
      if narray?(positions)
        unless positions.ndim == 1 || (positions.ndim == 2 && positions.shape.last == 3)
          raise ArgumentError, error
        end
      elsif positions.is_a?(Array) && positions.any?(Array)
        raise ArgumentError, error unless grid_shape(positions, 2)&.last == 3
      end

      components = float(positions).unpack('f*')
      raise ArgumentError, error unless (components.length % 3).zero?

      components.each_slice(3).to_a
    end

    def molecule_components(data, count, name)
      components = float(data).unpack('f*')
      raise ArgumentError, "Expected #{count} #{name} components" unless components.length == count

      components
    end

    def molecule_has_bonds?(positions, bond_delta)
      bond_delta = [bond_delta].pack('f').unpack1('f')
      return false unless bond_delta.positive? && positions.length >= 2

      # Match the tolerance used by GR3 when comparing squared distances.
      max_distance_squared = [bond_delta**2].pack('f').unpack1('f') - 0.001
      return false if max_distance_squared.negative?

      cells = {}
      neighbor_offsets = [-1, 0, 1].repeated_permutation(3).to_a
      positions.each do |x, y, z|
        ix, iy, iz = [x, y, z].map { |coordinate| (coordinate / bond_delta).floor }
        neighbor_offsets.each do |dx, dy, dz|
          neighbors = cells[[ix + dx, iy + dy, iz + dz]]
          next unless neighbors

          has_bond = neighbors.any? do |other_x, other_y, other_z|
            (x - other_x)**2 + (y - other_y)**2 + (z - other_z)**2 <= max_distance_squared
          end
          return true if has_bond
        end
        (cells[[ix, iy, iz]] ||= []) << [x, y, z]
      end
      false
    end

    def set_molecule_camera(positions, radii, rotation, tilt)
      rotation = rotation * Math::PI / 180
      tilt = tilt * Math::PI / 180
      sin_rotation, cos_rotation = Math.sin(rotation), Math.cos(rotation)
      sin_tilt, cos_tilt = Math.sin(tilt), Math.cos(tilt)
      towards_camera = [sin_tilt * sin_rotation, sin_tilt * cos_rotation, cos_tilt]
      up = [cos_tilt * sin_rotation, cos_tilt * cos_rotation, -sin_tilt]
      right = [cos_rotation, -sin_rotation, 0]

      center = positions.transpose.map { |axis| axis.minmax.sum / 2.0 }

      fov = 45
      half_fov = fov * Math::PI / 360
      padding = 3.0
      # Keep each atom's sphere inside the horizontal and vertical planes of a square view.
      sin_half_fov = Math.sin(half_fov)
      tan_half_fov = Math.tan(half_fov)
      distance = -Float::INFINITY
      closest = -Float::INFINITY
      farthest = Float::INFINITY
      positions.each_with_index do |position, i|
        relative = position.zip(center).map { |coordinate, origin| coordinate - origin }
        depth, horizontal, vertical = [towards_camera, right, up].map do |axis|
          relative.zip(axis).sum { |coordinate, component| coordinate * component }
        end
        radius = radii[i]
        extent = [horizontal.abs, vertical.abs].max
        distance = [distance, depth + extent / tan_half_fov + radius / sin_half_fov].max
        closest = [closest, depth + radius].max
        farthest = [farthest, depth - radius].min
      end
      distance += padding
      near = [distance - closest - padding, 0.1].max
      far = distance - farthest + padding

      camera = center.zip(towards_camera).map { |origin, component| origin + component * distance }
      cameralookat(*camera, *center, *up)
      setcameraprojectionparameters(fov, near, far)
    end

    def draw_slice_mesh(position, direction, up, color, scale)
      color = slice_draw_color(color)
      mesh = yield
      drawmesh(mesh, 1, position, direction, up, color, scale)
    ensure
      deletemesh(mesh) if mesh
    end

    def slice_draw_color(color)
      return color unless color.is_a?(Array) || narray?(color)

      components = color.to_a.flatten
      count = case getalphamode
              when TRANSPARENCY_TRANSMIT then 4
              when TRANSPARENCY_FILTER then 6
              else 3
              end
      return components if components.length >= count
      return components + [1.0] * (count - 3) if components.length == 3

      raise ArgumentError, "Expected RGB or at least #{count} color components for the active alpha mode"
    end

    def validate_isosurface_dimensions(shape)
      # gr3_isosurface uses nx as the loop bound for all three axes.
      if !shape || shape.length != 3 || shape.uniq.length != 1 || !shape.first.is_a?(Integer) || shape.first < 2
        raise ArgumentError, 'Expected a cubic grid with at least two voxels per axis'
      end
    end

    def isosurface_buffers(size, data, color, strides)
      strides = pack_isosurface_strides(strides)
      voxel_count = size**3
      if strides
        axis_strides = strides.unpack('i!*')
        unless strides.bytesize == 3 * Fiddle::SIZEOF_INT && axis_strides.all?(&:positive?)
          raise ArgumentError, 'Expected three positive strides'
        end

        # GR3 applies these strides to its own unpadded voxel buffer as well.
        used_voxels = (size - 1) * axis_strides.sum + 1
        raise ArgumentError, 'Isosurface strides exceed the cubic grid size' if used_voxels > voxel_count

        voxel_count = used_voxels
      end
      [pack_float_buffer(data, voxel_count, 'data'), pack_float_buffer(color, 3, 'color'), strides]
    end

    def pack_isosurface_strides(strides)
      return checked_int(strides) if strides.is_a?(Array) || narray?(strides)

      strides = strides.to_gr if strides.respond_to?(:to_gr)
      return strides if strides.nil? || strides.is_a?(String)

      pointer = strides.respond_to?(:to_ptr) ? strides.to_ptr : strides
      pointer = Fiddle::Pointer[pointer] unless pointer.is_a?(Fiddle::Pointer)
      return if pointer.null?

      bytes = 3 * Fiddle::SIZEOF_INT
      raise ArgumentError, 'Expected three positive strides' if pointer.size.positive? && pointer.size < bytes

      pointer[0, bytes]
    end

    # GR3 frees the buffers passed to its no-copy functions.
    def resolve_mesh_buffers(*buffers)
      buffers.map do |buffer|
        if !buffer.is_a?(Array) && !narray?(buffer) && buffer.respond_to?(:to_gr)
          buffer.to_gr
        else
          buffer
        end
      end
    end

    def ruby_mesh_buffers?(*buffers)
      ruby_owned = buffers.count { |buffer| buffer.is_a?(Array) || buffer.is_a?(String) || narray?(buffer) }
      return false if ruby_owned.zero?
      return true if ruby_owned == buffers.size

      raise ArgumentError, 'Cannot mix Ruby buffers and native pointers when creating a mesh without copying'
    end

    def _preprocess_createslicemesh(grid, step, offset)
      shape = grid_shape(grid, 3)
      raise ArgumentError, 'Expected a nonempty three-dimensional voxel grid' unless shape

      voxels = voxel_grid_to_uint16(grid)

      # step & offset
      nx, ny, nz = shape
      intervals = shape.map { |size| size - 1 }
      step = step.to_a if step
      offset = offset.to_a if offset
      if step.nil? && offset.nil?
        step = intervals.map { |count| count.zero? ? 0.0 : 2.0 / count }
        offset = intervals.map { |count| count.zero? ? 0.0 : -1.0 }
      elsif offset.nil?
        offset = intervals.zip(step).map { |count, spacing| -spacing * count / 2.0 }
      elsif step.nil?
        step = intervals.zip(offset).map { |count, origin| count.zero? ? 0.0 : -2.0 * origin / count }
      end

      step_x, step_y, step_z = step
      offset_x, offset_y, offset_z = offset

      # strides
      stride_x = ny * nz
      stride_y = nz
      stride_z = 1

      [voxels, nx, ny, nz, stride_x, stride_y, stride_z, step_x, step_y, step_z, offset_x, offset_y, offset_z]
    end

    def voxel_grid_to_uint16(grid)
      if grid.is_a?(Array)
        values = grid.flatten
        return uint16(values) if values.all?(Integer)
        unless values.all? { |value| value.is_a?(Numeric) && value.real? && value.finite? }
          raise ArgumentError, 'Expected a voxel grid containing finite real numbers'
        end

        return uint16(values.map { |value| (value.clamp(0, 1) * 65_535).to_i })
      end

      return grid if grid.is_a?(Numo::UInt16)

      if grid.is_a?(Numo::SFloat) || grid.is_a?(Numo::DFloat)
        input_max = 1.0
        values = grid.clip(0, 1).cast_to(Numo::DFloat)
      elsif grid.class.const_defined?(:MAX) && grid.class::MAX.is_a?(Integer)
        input_max = grid.class::MAX.to_f
        values = grid.cast_to(Numo::DFloat).clip(0, nil)
      else
        raise ArgumentError, 'Expected a voxel grid containing real numbers'
      end

      (values * (Numo::UInt16::MAX / input_max)).cast_to(Numo::UInt16)
    end
  end

  # InitAttribute
  IA_END_OF_LIST        = 0
  IA_FRAMEBUFFER_WIDTH  = 1
  IA_FRAMEBUFFER_HEIGHT = 2
  IA_NUM_THREADS        = 3

  # Error
  ERROR_NONE                   =  0
  ERROR_INVALID_VALUE          =  1
  ERROR_INVALID_ATTRIBUTE      =  2
  ERROR_INIT_FAILED            =  3
  ERROR_OPENGL_ERR             =  4
  ERROR_OUT_OF_MEM             =  5
  ERROR_NOT_INITIALIZED        =  6
  ERROR_CAMERA_NOT_INITIALIZED =  7
  ERROR_UNKNOWN_FILE_EXTENSION =  8
  ERROR_CANNOT_OPEN_FILE       =  9
  ERROR_EXPORT                 = 10

  # Quality
  QUALITY_OPENGL_NO_SSAA  = 0
  QUALITY_OPENGL_2X_SSAA  = 2
  QUALITY_OPENGL_4X_SSAA  = 4
  QUALITY_OPENGL_8X_SSAA  = 8
  QUALITY_OPENGL_16X_SSAA = 16
  QUALITY_POVRAY_NO_SSAA  = 0 + 1
  QUALITY_POVRAY_2X_SSAA  = 2 + 1
  QUALITY_POVRAY_4X_SSAA  = 4 + 1
  QUALITY_POVRAY_8X_SSAA  = 8 + 1
  QUALITY_POVRAY_16X_SSAA = 16 + 1

  # Drawable
  DRAWABLE_OPENGL = 1
  DRAWABLE_GKS    = 2

  # Projection
  PROJECTION_PERSPECTIVE  = 0
  PROJECTION_PARALLEL     = 1
  PROJECTION_ORTHOGRAPHIC = 2

  # SurfaceOption
  SURFACE_DEFAULT     =  0
  SURFACE_NORMALS     =  1
  SURFACE_FLAT        =  2
  SURFACE_GRTRANSFORM =  4
  SURFACE_GRCOLOR     =  8
  SURFACE_GRZSHADED   = 16

  TRANSPARENCY_OPAQUE   = 0
  TRANSPARENCY_TRANSMIT = 1
  TRANSPARENCY_FILTER   = 2

  VOLUME_EMISSION   = 0
  VOLUME_ABSORPTION = 1
  VOLUME_MIP        = 2

  ATOM_COLORS =
    [[0, 0, 0],
     [255, 255, 255], [217, 255, 255], [204, 128, 255],
     [194, 255, 0], [255, 181, 181], [144, 144, 144],
     [48, 80, 248], [255, 13, 13], [144, 224, 80],
     [179, 227, 245], [171, 92, 242], [138, 255, 0],
     [191, 166, 166], [240, 200, 160], [255, 128, 0],
     [255, 255, 48], [31, 240, 31], [128, 209, 227],
     [143, 64, 212], [61, 225, 0], [230, 230, 230],
     [191, 194, 199], [166, 166, 171], [138, 153, 199],
     [156, 122, 199], [224, 102, 51], [240, 144, 160],
     [80, 208, 80], [200, 128, 51], [125, 128, 176],
     [194, 143, 143], [102, 143, 143], [189, 128, 227],
     [225, 161, 0], [166, 41, 41], [92, 184, 209],
     [112, 46, 176], [0, 255, 0], [148, 255, 255],
     [148, 224, 224], [115, 194, 201], [84, 181, 181],
     [59, 158, 158], [36, 143, 143], [10, 125, 140],
     [0, 105, 133], [192, 192, 192], [255, 217, 143],
     [166, 117, 115], [102, 128, 128], [158, 99, 181],
     [212, 122, 0], [148, 0, 148], [66, 158, 176],
     [87, 23, 143], [0, 201, 0], [112, 212, 255],
     [255, 255, 199], [217, 225, 199], [199, 225, 199],
     [163, 225, 199], [143, 225, 199], [97, 225, 199],
     [69, 225, 199], [48, 225, 199], [31, 225, 199],
     [0, 225, 156], [0, 230, 117], [0, 212, 82],
     [0, 191, 56], [0, 171, 36], [77, 194, 255],
     [77, 166, 255], [33, 148, 214], [38, 125, 171],
     [38, 102, 150], [23, 84, 135], [208, 208, 224],
     [255, 209, 35], [184, 184, 208], [166, 84, 77],
     [87, 89, 97], [158, 79, 181], [171, 92, 0],
     [117, 79, 69], [66, 130, 150], [66, 0, 102],
     [0, 125, 0], [112, 171, 250], [0, 186, 255],
     [0, 161, 255], [0, 143, 255], [0, 128, 255],
     [0, 107, 255], [84, 92, 242], [120, 92, 227],
     [138, 79, 227], [161, 54, 212], [179, 31, 212],
     [179, 31, 186], [179, 13, 166], [189, 13, 135],
     [199, 0, 102], [204, 0, 89], [209, 0, 79],
     [217, 0, 69], [224, 0, 56], [230, 0, 46],
     [235, 0, 38], [255, 0, 255], [255, 0, 255],
     [255, 0, 255], [255, 0, 255], [255, 0, 255],
     [255, 0, 255], [255, 0, 255], [255, 0, 255],
     [255, 0, 255]].map! { |i| i.map! { |j| j / 255.0 } }

  atom_number = {}
  { H: 1, HE: 2, LI: 3, BE: 4, B: 5, C: 6, N: 7,
    O: 8, F: 9, NE: 10, NA: 11, MG: 12, AL: 13,
    SI: 14, P: 15, S: 16, CL: 17, AR: 18, K: 19,
    CA: 20, SC: 21, TI: 22, V: 23, CR: 24, MN: 25,
    FE: 26, CO: 27, NI: 28, CU: 29, ZN: 30, GA: 31,
    GE: 32, AS: 33, SE: 34, BR: 35, KR: 36, RB: 37,
    SR: 38, Y: 39, ZR: 40, NB: 41, MO: 42, TC: 43,
    RU: 44, RH: 45, PD: 46, AG: 47, CD: 48, IN: 49,
    SN: 50, SB: 51, TE: 52, I: 53, XE: 54, CS: 55,
    BA: 56, LA: 57, CE: 58, PR: 59, ND: 60, PM: 61,
    SM: 62, EU: 63, GD: 64, TB: 65, DY: 66, HO: 67,
    ER: 68, TM: 69, YB: 70, LU: 71, HF: 72, TA: 73,
    W: 74, RE: 75, OS: 76, IR: 77, PT: 78, AU: 79,
    HG: 80, TL: 81, PB: 82, BI: 83, PO: 84, AT: 85,
    RN: 86, FR: 87, RA: 88, AC: 89, TH: 90, PA: 91,
    U: 92, NP: 93, PU: 94, AM: 95, CM: 96, BK: 97,
    CF: 98, ES: 99, FM: 100, MD: 101, NO: 102,
    LR: 103, RF: 104, DB: 105, SG: 106, BH: 107,
    HS: 108, MT: 109, DS: 110, RG: 111, CN: 112,
    UUB: 112, UUT: 113, UUQ: 114, UUP: 115, UUH: 116,
    UUS: 117, UUO: 118 }.each do |key, value|
      atom_number[key] = value
      atom_number[key.to_s] = value # allow string keys
    end
  ATOM_NUMBERS = atom_number.freeze

  ATOM_VALENCE_RADII =
    [0, # Avoid atomic number to index conversion
     230, 930, 680, 350, 830, 680, 680, 680, 640,
     1120, 970, 1100, 1350, 1200, 750, 1020, 990,
     1570, 1330, 990, 1440, 1470, 1330, 1350, 1350,
     1340, 1330, 1500, 1520, 1450, 1220, 1170, 1210,
     1220, 1210, 1910, 1470, 1120, 1780, 1560, 1480,
     1470, 1350, 1400, 1450, 1500, 1590, 1690, 1630,
     1460, 1460, 1470, 1400, 1980, 1670, 1340, 1870,
     1830, 1820, 1810, 1800, 1800, 1990, 1790, 1760,
     1750, 1740, 1730, 1720, 1940, 1720, 1570, 1430,
     1370, 1350, 1370, 1320, 1500, 1500, 1700, 1550,
     1540, 1540, 1680, 1700, 2400, 2000, 1900, 1880,
     1790, 1610, 1580, 1550, 1530, 1510, 1500, 1500,
     1500, 1500, 1500, 1500, 1500, 1500, 1600, 1600,
     1600, 1600, 1600, 1600, 1600, 1600, 1600, 1600,
     1600, 1600, 1600, 1600, 1600, 1600].map { |i| i / 1000.0 }

  ATOM_RADII = ATOM_VALENCE_RADII.map { |i| i * 0.4 }
end
