# frozen_string_literal: true

module GR3
  # Packs Ruby and Numo arrays in the native format expected by GR3.
  module GR3Base
    extend GRCommons::DefineMethods

    VOLUME_ARRAY_TYPES = { 3 => :double, 5 => :double, 6 => :double }.freeze
    ARRAY_TYPES = {
      gr3_init: { 0 => :checked_int },
      gr3_createindexedmesh: { 6 => :checked_int },
      gr3_isosurface: { 6 => :checked_int },
      gr_volume: VOLUME_ARRAY_TYPES,
      gr_volume_2pass: VOLUME_ARRAY_TYPES
    }.freeze
    private_constant :ARRAY_TYPES, :VOLUME_ARRAY_TYPES

    define_ffi_methods(FFI,
                       prefix: 'gr3_',
                       default_type: :float,
                       array_types: ARRAY_TYPES)

    # Workaround for `gr_volume`
    # See https://github.com/sciapp/gr/issues/95
    define_ffi_methods(FFI,
                       prefix: 'gr_',
                       default_type: :float,
                       array_types: ARRAY_TYPES)
  end
  private_constant :GR3Base
end
