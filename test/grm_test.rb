# frozen_string_literal: true

require_relative 'test_helper'

require 'fiddle'
require 'numo/narray'
require 'weakref'

class GRMTest < Test::Unit::TestCase
  class << self
    def fiddle_supports_variadic_functions?
      Fiddle.const_defined?(:VERSION) &&
        (Gem::Version.new(Fiddle::VERSION) > Gem::Version.new('1.0.0'))
    end

    def startup
      require('grm') if fiddle_supports_variadic_functions?
    end
  end

  setup
  def check_fiddle
    omit_unless GRMTest.fiddle_supports_variadic_functions?
  end

  def test_grm_ffi_lib
    assert_kind_of(String, GRM.ffi_lib)
  end

  def test_version
    assert_kind_of(String, GRM::VERSION)
  end

  class ArgsTest < self
    def test_empty
      GRM::Args.new
    end

    def test_string
      args = GRM::Args.new(x: 'hello')
      Fiddle::Pointer.malloc(Fiddle::SIZEOF_VOIDP, Fiddle::RUBY_FREE) do |output|
        GRM.args_values(args, 'x', 's', :voidp, output)
        assert_equal('hello', Fiddle::Pointer.read(output[0, output.size].unpack1('J'), 5))
      end
    end

    def test_integer
      args = GRM::Args.new(x: 29)
      Fiddle::Pointer.malloc(Fiddle::SIZEOF_INT, Fiddle::RUBY_FREE) do |output|
        GRM.args_values(args, 'x', 'i', :voidp, output)
        assert_equal([29], output[0, output.size].unpack('i'))
      end
    end

    def test_float
      args = GRM::Args.new(x: 2.9)
      Fiddle::Pointer.malloc(Fiddle::SIZEOF_DOUBLE, Fiddle::RUBY_FREE) do |output|
        GRM.args_values(args, 'x', 'd', :voidp, output)
        assert_equal([2.9], output[0, output.size].unpack('d'))
      end
    end

    def test_bool
      args = GRM::Args.new(x: true)
      Fiddle::Pointer.malloc(Fiddle::SIZEOF_INT, Fiddle::RUBY_FREE) do |output|
        GRM.args_values(args, 'x', 'i', :voidp, output)
        assert_equal([1], output[0, output.size].unpack('i'))
      end
    end

    def test_args
      sub_args = GRM::Args.new
      args = GRM::Args.new(x: sub_args)
      Fiddle::Pointer.malloc(Fiddle::SIZEOF_VOIDP, Fiddle::RUBY_FREE) do |output|
        GRM.args_values(args, 'x', 'a', :voidp, output)
        assert_equal(sub_args.address, output[0, output.size].unpack1('J'))
      end
    end

    def test_hash
      args = GRM::Args.new(x: { sub: 29 })
      Fiddle::Pointer.malloc(Fiddle::SIZEOF_VOIDP, Fiddle::RUBY_FREE) do |output|
        GRM.args_values(args, 'x', 'a', :voidp, output)
        address = output[0, output.size].unpack1('J')
        Fiddle::Pointer.malloc(Fiddle::SIZEOF_INT, Fiddle::RUBY_FREE) do |sub_output|
          GRM.args_values(address, 'sub', 'i', :voidp, sub_output)
          assert_equal([29], sub_output[0, sub_output.size].unpack('i'))
        end
      end
    end

    def test_array_string
      args = GRM::Args.new(x: %w[hello world])
      Fiddle::Pointer.malloc(Fiddle::SIZEOF_VOIDP, Fiddle::RUBY_FREE) do |output|
        GRM.args_values(args, 'x', 'S', :voidp, output)
        address = output[0, output.size].unpack1('J')
        value_addresses = Fiddle::Pointer.read(address, Fiddle::SIZEOF_VOIDP * 2).unpack('J*')
        values = value_addresses.collect do |value_address|
          Fiddle::Pointer.read(value_address, 5)
        end
        assert_equal(%w[hello world], values)
      end
    end

    def test_native_string_array_outlives_its_ruby_input
      args = GRM::Args.new
      source = String.new('native label')
      reference = WeakRef.new(source)
      args.push(:labels, [source])
      source = nil
      GC.start

      assert(!reference.weakref_alive?)
      Fiddle::Pointer.malloc(Fiddle::SIZEOF_VOIDP, Fiddle::RUBY_FREE) do |output|
        assert_equal 1, GRM.args_values(args, 'labels', 'S', :voidp, output)
        assert_equal 'native label', output.ptr.ptr.to_s
      end
    end

    def test_array_integer
      args = GRM::Args.new(z_dims: [2, 9])
      assert_equal [2, 9], read_integer_array(args, 'z_dims', 2)
    end

    def test_integer_coordinates_use_double_arrays
      args = GRM::Args.new(x: [1, 2], 'y' => [3, 4], z: Numo::Int32[5, 6])

      assert_equal [1.0, 2.0], read_double_array(args, 'x', 2)
      assert_equal [3.0, 4.0], read_double_array(args, 'y', 2)
      assert_equal [5.0, 6.0], read_double_array(args, 'z', 2)
    end

    def test_integer_plot_options
      args = GRM::Args.new(line_width: 3, 'marker_size' => 2, rotation: 45)
      assert_equal 3.0, read_double(args, 'line_width')
      assert_equal 2.0, read_double(args, 'marker_size')
      assert_equal 45.0, read_double(args, 'rotation')
    end

    def test_integer_ranges_and_vectors
      args = GRM::Args.new(x_lim: [0, 10], y_range: [-2, 3], u: Numo::Int32[0, 1], v: [-1, 2])
      assert_equal [0.0, 10.0], read_double_array(args, 'x_lim', 2)
      assert_equal [-2.0, 3.0], read_double_array(args, 'y_range', 2)
      assert_equal [0.0, 1.0], read_double_array(args, 'u', 2)
      assert_equal [-1.0, 2.0], read_double_array(args, 'v', 2)
    end

    def test_color_index_and_rgb
      args = GRM::Args.new(line_color: 2, marker_color: [1, 0, 0], border_color: [0, 1, 0])
      Fiddle::Pointer.malloc(Fiddle::SIZEOF_INT, Fiddle::RUBY_FREE) do |output|
        assert_equal 1, GRM.args_values(args, 'line_color', 'i', :voidp, output)
        assert_equal 2, output[0, output.size].unpack1('i')
      end
      assert_equal [1.0, 0.0, 0.0], read_double_array(args, 'marker_color', 3)
      assert_equal [0.0, 1.0, 0.0], read_double_array(args, 'border_color', 3)
    end

    def test_image_data_and_color_indices
      args = GRM::Args.new(c: [[1, 2], [3, 4]], kind: 'imshow')
      assert_equal [1.0, 2.0, 3.0, 4.0], read_double_array(args, 'c', 4)
      assert_equal [2, 2], read_integer_array(args, 'c_dims', 2)

      args = GRM::Args.new(kind: 'barplot', c: [2, 3])
      assert_equal [2, 3], read_integer_array(args, 'c', 2)
    end

    def test_polar_coordinates_and_bin_counts
      args = GRM::Args.new(theta: [0, 1], r: [2, 3])
      assert_equal [0.0, 1.0], read_double_array(args, 'theta', 2)
      assert_equal [2.0, 3.0], read_double_array(args, 'r', 2)
      args.push(:bin_counts, 1)
      assert_equal [0, 1], read_integer_array(args, 'theta', 2)
      args.push(:bin_counts, false)
      assert_equal [0.0, 1.0], read_double_array(args, 'theta', 2)
    end

    def test_kind_change_does_not_restore_replaced_color_values
      args = GRM::Args.new(c: [2, 3])
      args.push(:c, true)
      args.push(:kind, 'scatter')

      Fiddle::Pointer.malloc(Fiddle::SIZEOF_INT, Fiddle::RUBY_FREE) do |output|
        assert_equal 1, GRM.args_values(args, 'c', 'i', :voidp, output)
        assert_equal 1, output[0, output.size].unpack1('i')
      end
    end

    def test_bin_counts_change_does_not_restore_replaced_angles
      args = GRM::Args.new(theta: [1, 2])
      args.push(:theta, 'replacement')
      args.push(:bin_counts, true)

      Fiddle::Pointer.malloc(Fiddle::SIZEOF_VOIDP, Fiddle::RUBY_FREE) do |output|
        assert_equal 1, GRM.args_values(args, 'theta', 's', :voidp, output)
        assert_equal 'replacement', output.ptr.to_s
      end
    end

    def test_nested_polar_histogram_uses_parent_bin_counts
      series = GRM::Args.new(theta: [2, 4, 3])
      args = GRM::Args.new(kind: 'polar_histogram', bin_counts: true, series: [series])

      assert_equal [2, 4, 3], read_integer_array(series, 'theta', 3)
      assert_equal 1, GRM.plot(args)

      args.push(:bin_counts, false)
      assert_equal [2.0, 4.0, 3.0], read_double_array(series, 'theta', 3)
      args.push(:bin_counts, true)
      assert_equal [2, 4, 3], read_integer_array(series, 'theta', 3)
    ensure
      GRM.finalize
    end

    def test_invalid_nested_counts_leave_the_angles_unchanged
      first = GRM::Args.new(theta: [2, 4, 3])
      second = GRM::Args.new(theta: [0.5, 1.5, 2.5])
      args = GRM::Args.new(kind: 'polar_histogram', series: [first, second])

      assert_raise(ArgumentError) { args.push(:bin_counts, true) }
      assert_equal 0, GRM.args_contains(args, 'bin_counts')
      assert_equal [2.0, 4.0, 3.0], read_double_array(first, 'theta', 3)
    end

    def test_series_color_data_follows_plot_kind
      scatter = GRM::Args.new(c: [2, 3])
      bars = GRM::Args.new(c: [4, 5])
      args = GRM::Args.new(series: [scatter, bars])
      args.push(:kind, %w[scatter barplot])
      assert_equal [2.0, 3.0], read_double_array(scatter, 'c', 2)
      assert_equal [4, 5], read_integer_array(bars, 'c', 2)
    end

    def test_nested_hash_colors_are_packed_using_the_parent_kind
      series = { x: [1, 2], y: [3, 4], c: [2**31, 2**32] }
      args = GRM::Args.new(series: series, kind: 'scatter')
      Fiddle::Pointer.malloc(Fiddle::SIZEOF_VOIDP, Fiddle::RUBY_FREE) do |output|
        assert_equal 1, GRM.args_values(args, 'series', 'a', :voidp, output)
        assert_equal [2**31, 2**32].map(&:to_f), read_double_array(output.ptr, 'c', 2)
      end

      args = GRM::Args.new(series: [{ c: [2, 3] }, series], kind: %w[barplot scatter])
      Fiddle::Pointer.malloc(Fiddle::SIZEOF_VOIDP, Fiddle::RUBY_FREE) do |output|
        assert_equal 1, GRM.args_values(args, 'series', 'A', :voidp, output)
        bar, scatter = output.ptr[0, 2 * Fiddle::SIZEOF_VOIDP].unpack('J*')
        assert_equal [2, 3], read_integer_array(bar, 'c', 2)
        assert_equal [2**31, 2**32].map(&:to_f), read_double_array(scatter, 'c', 2)
      end
    end

    def test_annotation_coordinates
      args = GRM::Args.new(x: 1, text: 'label', y: 2)
      assert_equal 1.0, read_double(args, 'x')
      assert_equal 2.0, read_double(args, 'y')
    end

    def test_error_bar_arrays
      args = GRM::Args.new(absolute: [[1, 2], [3, 4]], relative: [0, 1])
      assert_equal [0.0, 1.0], read_double_array(args, 'relative', 2)
      Fiddle::Pointer.malloc(2 * Fiddle::SIZEOF_VOIDP, Fiddle::RUBY_FREE) do |output|
        down = output
        up = output + Fiddle::SIZEOF_VOIDP
        assert_equal 1, GRM.args_values(args, 'absolute', 'DD', :voidp, down, :voidp, up)
        assert_equal [1.0, 2.0], down.ptr[0, 2 * Fiddle::SIZEOF_DOUBLE].unpack('d*')
        assert_equal [3.0, 4.0], up.ptr[0, 2 * Fiddle::SIZEOF_DOUBLE].unpack('d*')
      end
    end

    def test_asymmetric_error_bars_plot_without_a_dimensions_key
      args = GRM::Args.new(kind: 'line', x: [1, 2], y: [4, 6], error: [[0.2, 0.4], [0.3, 0.5]])

      assert_equal 0, GRM.args_contains(args, 'error_dims')
      assert_equal 1, GRM.plot(args)
    ensure
      GRM.finalize
    end

    def test_invalid_array_elements
      assert_raise(ArgumentError) { GRM::Args.new(y: [1, 'oops', 2]) }
      assert_raise(ArgumentError) { GRM::Args.new(x: [1.0, nil]) }
      assert_raise(ArgumentError) { GRM::Args.new(labels: ['a', 2]) }
      assert_raise(ArgumentError) { GRM::Args.new(line_color: [1, 0]) }
    end

    def test_integer_arguments
      args = GRM::Args.new(z_dims: [2.0, 3.0])
      assert_equal [2, 3], read_integer_array(args, 'z_dims', 2)
      assert_raise(ArgumentError) { GRM::Args.new(z_dims: [2, 3.5]) }
      assert_raise(ArgumentError) { GRM::Args.new(num_bins: 2.5) }
      assert_raise(RangeError) { GRM::Args.new(values: [2**31]) }
    end

    def test_array_float
      args = GRM::Args.new(x: [2.9, -9.2])
      assert_equal [2.9, -9.2], read_double_array(args, 'x', 2)
    end

    def test_array_mixed_numeric
      args = GRM::Args.new(x: [2, 9.2])
      assert_equal [2.0, 9.2], read_double_array(args, 'x', 2)
    end

    def test_array_args
      sub_args1 = GRM::Args.new
      sub_args2 = GRM::Args.new
      args = GRM::Args.new(x: [sub_args1, sub_args2])
      Fiddle::Pointer.malloc(Fiddle::SIZEOF_VOIDP, Fiddle::RUBY_FREE) do |output|
        GRM.args_values(args, 'x', 'A', :voidp, output)
        address = output[0, output.size].unpack1('J')
        assert_equal([sub_args1.address, sub_args2.address],
                     Fiddle::Pointer.read(address, Fiddle::SIZEOF_VOIDP * 2).unpack('J*'))
      end
    end

    def test_array_hash
      args = GRM::Args.new(x: [{ sub1: 29 }, { sub2: 2.9 }])
      Fiddle::Pointer.malloc(Fiddle::SIZEOF_VOIDP, Fiddle::RUBY_FREE) do |output|
        GRM.args_values(args, 'x', 'A', :voidp, output)
        address = output[0, output.size].unpack1('J')
        args_addresses = Fiddle::Pointer.read(address, Fiddle::SIZEOF_VOIDP * 2).unpack('J*')
        Fiddle::Pointer.malloc(Fiddle::SIZEOF_INT, Fiddle::RUBY_FREE) do |sub1_output|
          GRM.args_values(args_addresses[0], 'sub1', 'i', :voidp, sub1_output)
          assert_equal([29], sub1_output[0, sub1_output.size].unpack('i'))
        end
        Fiddle::Pointer.malloc(Fiddle::SIZEOF_DOUBLE, Fiddle::RUBY_FREE) do |sub2_output|
          GRM.args_values(args_addresses[1], 'sub2', 'd', :voidp, sub2_output)
          assert_equal([2.9], sub2_output[0, sub2_output.size].unpack('d'))
        end
      end
    end

    def test_clear_releases_nested_args
      grandchild = GRM::Args.new
      child = GRM::Args.new(nested: grandchild)
      parent = GRM::Args.new(series: [child])

      parent.clear

      assert_raise(GRM::Error) { child.push(:x, 1) }
      assert_raise(GRM::Error) { grandchild.address }
      assert_raise(GRM::Error) { GRM.args_contains(child, 'nested') }
      assert_equal 1, parent.push(:x, 1)
    end

    def test_replacing_nested_args_releases_the_previous_child
      child = GRM::Args.new
      parent = GRM::Args.new(series: child)

      parent.push(:series, 1)

      assert_raise(GRM::Error) { child.clear }
      assert_equal 1, parent.push(:kind, 'scatter')
    end

    def test_args_cannot_be_owned_by_multiple_entries
      child = GRM::Args.new
      assert_raise(ArgumentError) { GRM::Args.new(series: [child, child]) }
      parent = GRM::Args.new(series: child)
      assert_raise(ArgumentError) { GRM::Args.new(series: child) }
      assert_raise(ArgumentError) { parent.push(:other, child) }
      assert_raise(TypeError) { child.dup }
    end

    def test_nested_args_cannot_form_cycles
      child = GRM::Args.new
      parent = GRM::Args.new(series: child)

      assert_raise(ArgumentError) { parent.push(:other, parent) }
      assert_raise(ArgumentError) { child.push(:other, parent) }
    end

    def test_try_convert
      converted = GRM::Args.try_convert(value: 29)
      assert_kind_of GRM::Args, converted
      assert_equal 1, GRM.args_contains(converted, 'value')
      assert_nil GRM::Args.try_convert(29)
    end

    def test_symbol_key_and_clear
      args = GRM::Args.new(value: 29)
      assert_equal 1, GRM.args_contains(args, 'value')

      args.clear
      assert_equal 0, GRM.args_contains(args, 'value')
    end

    def test_empty_array_is_rejected
      error = assert_raise(ArgumentError) { GRM::Args.new(values: []) }
      assert_equal "Array value for key 'values' cannot be empty", error.message
    end

    def test_ragged_matrix_is_rejected
      error = assert_raise(ArgumentError) { GRM::Args.new(values: [[1, 2], [3]]) }
      assert_equal "All rows in 2D array for key 'values' must have the same length", error.message
    end

    def test_two_dimensional_array_is_flattened_with_dimensions
      args = GRM::Args.new(values: [[1, 2, 3], [4, 5, 6]])
      assert_equal [1, 2, 3, 4, 5, 6], read_integer_array(args, 'values', 6)
      assert_equal [3, 2], read_integer_array(args, 'values_dims', 2)
    end

    def test_one_dimensional_narray
      args = GRM::Args.new(values: Numo::Int32[2, 9])
      assert_equal [2, 9], read_integer_array(args, 'values', 2)
    end

    def test_two_dimensional_narray
      args = GRM::Args.new(values: Numo::Int32[[1, 2], [3, 4]])
      assert_equal [1, 2, 3, 4], read_integer_array(args, 'values', 4)
      assert_equal [2, 2], read_integer_array(args, 'values_dims', 2)
    end

    def test_narray_with_more_than_two_dimensions_is_rejected
      error = assert_raise(ArgumentError) do
        GRM::Args.new(values: Numo::Int32.zeros(2, 2, 2))
      end
      assert_equal "Numo::NArray with dimension > 2 is not supported for key 'values'", error.message
    end

    private

    def read_double(args, key)
      Fiddle::Pointer.malloc(Fiddle::SIZEOF_DOUBLE, Fiddle::RUBY_FREE) do |output|
        assert_equal 1, GRM.args_values(args, key, 'd', :voidp, output), key
        output[0, output.size].unpack1('d')
      end
    end

    def read_double_array(args, key, length)
      Fiddle::Pointer.malloc(Fiddle::SIZEOF_VOIDP, Fiddle::RUBY_FREE) do |output|
        assert_equal 1, GRM.args_values(args, key, 'D', :voidp, output), key
        output.ptr[0, Fiddle::SIZEOF_DOUBLE * length].unpack('d*')
      end
    end

    def read_integer_array(args, key, length)
      Fiddle::Pointer.malloc(Fiddle::SIZEOF_VOIDP, Fiddle::RUBY_FREE) do |output|
        assert_equal 1, GRM.args_values(args, key, 'I', :voidp, output), key
        address = output[0, output.size].unpack1('J')
        Fiddle::Pointer.read(address, Fiddle::SIZEOF_INT * length).unpack('i*')
      end
    end
  end
end
