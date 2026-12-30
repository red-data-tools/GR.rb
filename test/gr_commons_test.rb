# frozen_string_literal: true

require_relative 'test_helper'
require_relative '../lib/gr_commons/gr_commons'

require 'numo/narray'

class GRCommonsTest < Test::Unit::TestCase
  def setup
    @utils = Module.new { extend GRCommons::GRCommonUtils }
    @supportedtypes = GRCommons::GRCommonUtils::SUPPORTED_TYPES
  end

  def test_version
    assert_kind_of String, GRCommons::VERSION
  end

  def test_equal_length_array
    a = [1, 2, 3, 4, 5]
    b = [11, 12, 13, 14, 15]
    assert_equal 5, @utils.send(:equal_length, a, b)
  end

  def test_equal_length_narray
    a = Numo::DFloat[1, 2, 3, 4, 5]
    b = Numo::DFloat[11, 12, 13, 14, 15]
    assert_equal 5, @utils.send(:equal_length, a, b)
  end

  def test_equal_length_array_error
    a = [1, 2, 3, 4, 5]
    b = [11, 12, 13, 14, 15, 16]
    e = assert_raises ArgumentError do
      @utils.send(:equal_length, a, b)
    end

    assert_equal 'Sequences must have same length.', e.message
  end

  def test_equal_length_narray_error
    a = Numo::DFloat[1, 2, 3, 4, 5]
    b = Numo::DFloat[11, 12, 13, 14, 15, 16]
    e = assert_raises ArgumentError do
      @utils.send(:equal_length, a, b)
    end

    assert_equal 'Sequences must have same length.', e.message
  end

  def test_convert_array_into_ffi_pointer
    a = [1, 2, 3, 4, 5]
    @supportedtypes.each do |type|
      b = @utils.send(type, a)
      c = GRCommons::Fiddley::Utils.str2array(type, b)
      assert_equal(a, c)
    end
  end

  def test_convert_narray_into_ffi_pointer
    [Numo::Int32[1, 2, 3, 4, 5],
     Numo::UInt8[1, 2, 3, 4, 5],
     Numo::Int64[1, 2, 3, 4, 5],
     Numo::SFloat[1, 2, 3, 4, 5],
     Numo::DFloat[1, 2, 3, 4, 5]].each do |a|
      @supportedtypes.each do |type|
        b = @utils.send(type, a)
        c = GRCommons::Fiddley::Utils.str2array(type, b)
        assert_equal(a.to_a, c)
      end
    end
  end

  def test_checked_integer_arrays
    assert_equal [0, 255], @utils.send(:uint8, [0, 255]).unpack('C*')
    assert_equal [0, 65_535], @utils.send(:uint16, Numo::UInt16[0, 65_535]).unpack('S*')
    assert_equal [-2**31, 2**31 - 1], @utils.send(:checked_int, Numo::Int64[-2**31, 2**31 - 1]).unpack('l*')

    assert_raise(RangeError) { @utils.send(:uint8, [256]) }
    assert_raise(RangeError) { @utils.send(:uint16, Numo::Int32[-1, 65_536]) }
    assert_raise(RangeError) { @utils.send(:checked_int, [2**31]) }
    assert_raise(ArgumentError) { @utils.send(:checked_int, [1.5]) }
  end

  def test_pack_byte_swapped_narray_in_host_order
    utils = GRCommons::GRCommonUtils
    {
      uint16: [Numo::UInt16[257, 1024], :uint16],
      checked_int: [Numo::Int32[-258, 1024], :int32],
      int: [Numo::Int64[-258, 1024], :int32],
      uint: [Numo::UInt32[257, 1024], :uint32],
      double: [Numo::DFloat[1.25, -2.5], :double],
      float: [Numo::SFloat[1.25, -2.5], :float]
    }.each do |conversion, (array, type)|
      swapped = array.to_swapped
      bytes = utils.public_send(conversion, swapped)
      assert_equal array.to_a, GRCommons::Fiddley::Utils.str2array(type, bytes), conversion.to_s
      assert_true swapped.byte_swapped?
    end

    assert_equal [257, 1024], utils.uint16(Numo::Int32[257, 1024].to_swapped).unpack('S*')
  end

  def test_image_integer_packing_preserves_color_bits
    assert_equal [0xffffffff], @utils.send(:uint, [-1]).unpack('L*')
    assert_equal [0xffffffff], @utils.send(:int, [0xffffffff]).unpack('L*')
  end

  def test_convert_bool_array
    data = [true, false]
    binary = GRCommons::Fiddley::Utils.array2str(:bool, data)
    assert_equal(data, GRCommons::Fiddley::Utils.str2array(:bool, binary))
  end

  def test_memory_pointer_read_float
    value = 1.25
    pointer = GRCommons::Fiddley::MemoryPointer.new(:float)
    pointer.write_float(value)
    assert_equal(value, pointer.read_float)
  end

  def test_memory_pointer_write_bytes_default_length
    pointer = GRCommons::Fiddley::MemoryPointer.new(:char, 4)
    pointer.write_bytes('abcd')
    assert_equal('abcd', pointer.read_bytes(4))
  end

  def test_inquiry_rejects_invalid_descriptors_before_yielding
    [{}, { int: 2, double: 3 }, { double: -1 }, { int: 1.5 }, :size_t, :bytes, [:int, { pointer: 2 }]].each do |descriptor|
      assert_raise(ArgumentError) do
        @utils.send(:inquiry, descriptor) { flunk 'Invalid inquiry reached the block' }
      end
    end
  end

  def test_inquiry_uses_the_descriptors_validated_before_yielding
    counts = { int: 2 }
    descriptors = [counts, :double]
    result = @utils.send(:inquiry, descriptors) do |ints, double|
      ints.write_array_of_int([1, 2])
      double.write_double(2.5)
      counts[:int] = 3
      descriptors.pop
    end
    assert_equal [[1, 2], 2.5], result
  end

  def test_inquiry_with_empty_output_array
    result = @utils.send(:inquiry, int: 0) do |pointer|
      assert_equal 0, pointer.size
    end
    assert_equal [], result
  end

  def test_inquiry_int
    a = 3
    b = @utils.send(:inquiry_int) do |pt|
      pt.write_int a
    end
    assert_equal(a, b)

    a = 3
    b = @utils.send(:inquiry, :int) do |pt|
      pt.write_int a
    end
    assert_equal(a, b)
  end

  def test_inquiry_int_overflow
    a = 2_147_483_648
    b = @utils.send(:inquiry_int) do |pt|
      pt.write_int a
    end
    assert_equal(-2_147_483_648, b)

    a = 2_147_483_648
    b = @utils.send(:inquiry, :int) do |pt|
      pt.write_int a
    end
    assert_equal(-2_147_483_648, b)
  end

  def test_inquiry_double
    a = 3.3
    b = @utils.send(:inquiry_double) do |pt|
      pt.write_double a
    end
    assert_equal(a, b)

    a = 3.3
    b = @utils.send(:inquiry, :double) do |pt|
      pt.write_double a
    end
    assert_equal(a, b)
  end

  def test_inquiry_uint
    a = 2_147_483_648
    b = @utils.send(:inquiry_uint) do |pt|
      pt.write_uint a
    end
    assert_equal(a, b)

    a = 2_147_483_648
    b = @utils.send(:inquiry, :uint) do |pt|
      pt.write_uint a
    end
    assert_equal(a, b)
  end

  def test_inquiry_hash_int
    a = [1, 2, 3]
    b = @utils.send(:inquiry, int: 3) do |pt|
      pt.write_array_of_int(a)
    end
    assert_equal(a, b)
  end

  def test_inquiry_hash_double
    a = [1.1, 2.2, 3.3]
    b = @utils.send(:inquiry, double: 3) do |pt|
      pt.write_array_of_double(a)
    end
    assert_equal(a, b)
  end

  def test_inquiry_hash_int_and_double
    a = [1, 2, 3]
    b = [1.1, 2.2, 3.3, 4.4]
    c = @utils.send(:inquiry, [{ int: 3 }, { double: 4 }]) do |pa, pb|
      pa.write_array_of_int(a)
      pb.write_array_of_double(b)
    end
    assert_equal([a, b], c)
  end
end
