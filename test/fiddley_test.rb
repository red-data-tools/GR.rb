# frozen_string_literal: true

require_relative 'test_helper'
require_relative '../lib/gr_commons/fiddley'

class FiddleyTest < Test::Unit::TestCase
  Utils = GRCommons::Fiddley::Utils
  MemoryPointer = GRCommons::Fiddley::MemoryPointer

  def test_type_sizes
    {
      char: Fiddle::SIZEOF_CHAR, short: Fiddle::SIZEOF_SHORT,
      int: Fiddle::SIZEOF_INT, long: Fiddle::SIZEOF_LONG,
      long_long: Fiddle::SIZEOF_LONG_LONG, float: Fiddle::SIZEOF_FLOAT,
      double: Fiddle::SIZEOF_DOUBLE, size_t: Fiddle::SIZEOF_SIZE_T,
      pointer: Fiddle::SIZEOF_VOIDP
    }.each do |type, size|
      assert_equal size, Utils.type2size(type), type.to_s
    end

    error = assert_raise(RuntimeError) { Utils.type2size(:imaginary) }
    assert_equal 'unknown type imaginary', error.message
  end

  def test_fiddle_types
    {
      char: Fiddle::TYPE_CHAR, uchar: -Fiddle::TYPE_CHAR,
      short: Fiddle::TYPE_SHORT, ushort: -Fiddle::TYPE_SHORT,
      int: Fiddle::TYPE_INT, uint: -Fiddle::TYPE_INT,
      long: Fiddle::TYPE_LONG,
      ulong: -Fiddle::TYPE_LONG, long_long: Fiddle::TYPE_LONG_LONG,
      ulong_long: -Fiddle::TYPE_LONG_LONG, float: Fiddle::TYPE_FLOAT,
      double: Fiddle::TYPE_DOUBLE, size_t: Fiddle::TYPE_SIZE_T,
      pointer: Fiddle::TYPE_VOIDP,
      void: Fiddle::TYPE_VOID
    }.each do |type, fiddle_type|
      assert_equal fiddle_type, Utils.type2type(type), type.to_s
    end

    error = assert_raise(RuntimeError) { Utils.type2type(:imaginary) }
    assert_equal 'unknown type imaginary', error.message
  end

  def test_array_conversion_errors
    error = assert_raise(RuntimeError) do
      Utils.array2str(:imaginary, [1])
    end
    assert_equal 'unknown type imaginary', error.message
    error = assert_raise(RuntimeError) do
      Utils.str2array(:imaginary, "\0")
    end
    assert_equal 'unknown type imaginary', error.message
  end

  def test_size_t_array
    values = [1, (1 << (Fiddle::SIZEOF_SIZE_T * 8)) - 1]
    bytes = Utils.array2str(:size_t, values)
    assert_equal values, Utils.str2array(:size_t, bytes)
  end

  def test_pointer_array
    pointer = Fiddle::Pointer['target']
    bytes = Utils.array2str(:pointer, [pointer, nil])
    assert_equal [pointer.to_i, 0], bytes.unpack('J*')
    assert_same pointer, Utils.str2array(:pointer, bytes).first

    target, null = Utils.str2array(:pointer, [pointer.to_i, 0].pack('J*'))
    assert_kind_of Fiddle::Pointer, target
    assert_equal pointer.to_i, target.to_i
    assert_true null.null?
  end

  def test_string_array_in_memory
    values = ['one', nil, 'two']
    pointer = MemoryPointer.new(:string, values.size)
    pointer.write_bytes(Utils.array2str(:string, values))
    assert_equal values, Utils.str2array(:string, pointer.read_bytes(pointer.size))
  end

  def test_read_array_of_string
    first = Fiddle::Pointer['one']
    last = Fiddle::Pointer['two']
    pointer = MemoryPointer.new(:string, 3)
    pointer.write_bytes([first.to_i, 0, last.to_i].pack('J*'))
    assert_equal ['one'], pointer.read_array_of_string
    assert_equal ['one', nil, 'two'], pointer.read_array_of_string(3)
    assert_raise(IndexError) { pointer.read_array_of_string(4) }
  end

  def test_pointer_array_in_memory
    target = Fiddle::Pointer['target']
    pointer = MemoryPointer.new(:pointer)
    pointer.write_bytes(Utils.array2str(:pointer, [target]))
    assert_same target, Utils.str2array(:pointer, pointer.read_bytes(pointer.size)).first

    pointer.to_ptr[0, pointer.size] = [0].pack('J')
    assert_true Utils.str2array(:pointer, pointer.read_bytes(pointer.size)).first.null?
  end

  def test_pointer_array_retains_references_after_partial_writes_and_reads
    first = Fiddle::Pointer['first']
    second = Fiddle::Pointer['second']
    width = Fiddle::SIZEOF_VOIDP
    pointer = MemoryPointer.new(:pointer, 2)
    packed = Utils.array2str(:pointer, [first, second])

    pointer.put_bytes(width, packed, width, width)
    pointer.put_bytes(0, packed, 0, width)
    assert_same first, pointer.read_pointer
    assert_same second, Utils.str2array(:pointer, pointer.get_bytes(width, width)).first

    pointer.put_bytes(width, Utils.array2str(:pointer, [nil]))
    actual_first, actual_second = Utils.str2array(:pointer, pointer.read_bytes(pointer.size))
    assert_same first, actual_first
    assert_true actual_second.null?

    # Copies of unchanged bytes and wrappers of the same buffer retain the owner.
    pointer.put_bytes(0, pointer.get_bytes(0, 1))
    assert_same first, MemoryPointer.new(:pointer, pointer.to_ptr).read_pointer
  end

  def test_string_array_retains_references_after_partial_writes_and_reads
    pointer = MemoryPointer.new(:string, 2)
    width = Fiddle::SIZEOF_VOIDP
    pointer.put_bytes(0, Utils.array2str(:string, ['first']))
    pointer.put_bytes(width, Utils.array2str(:string, ['second']))

    assert_equal ['second'], Utils.str2array(:string, pointer.get_bytes(width, width))
    assert_equal %w[first second], pointer.read_array_of_string(2)
  end

  def test_signed_integer_accessors
    { 8 => [-2, 3], 16 => [-200, 300], 32 => [-20_000, 30_000],
      64 => [-2_000_000_000, 3_000_000_000] }.each do |bits, values|
      pointer = MemoryPointer.new(:char, bits / 8 * values.size)
      pointer.public_send("write_array_of_int#{bits}", values)
      assert_equal values, pointer.public_send("read_array_of_int#{bits}", values.size)
    end

    pointer = MemoryPointer.new(:int, 2)
    pointer.put_int32(Fiddle::SIZEOF_INT, -29)
    assert_equal(-29, pointer.get_int32(Fiddle::SIZEOF_INT))
  end

  def test_unsigned_integer_accessors
    { 8 => [2, 250], 16 => [200, 60_000], 32 => [20_000, 3_000_000_000],
      64 => [2_000_000_000, 9_000_000_000] }.each do |bits, values|
      pointer = MemoryPointer.new(:char, bits / 8 * values.size)
      pointer.public_send("write_array_of_uint#{bits}", values)
      assert_equal values, pointer.public_send("read_array_of_uint#{bits}", values.size)
    end

    pointer = MemoryPointer.new(:uint, 2)
    pointer.put_uint32(Fiddle::SIZEOF_INT, 29)
    assert_equal 29, pointer.get_uint32(Fiddle::SIZEOF_INT)
  end

  def test_float_and_double_accessors
    float_pointer = MemoryPointer.new(:float, 3)
    float_pointer.write_array_of_float([1.25, 2.5, 3.75])
    assert_equal [1.25, 2.5, 3.75], float_pointer.read_array_of_float(3)

    double_pointer = MemoryPointer.new(:double, 3)
    double_pointer.write_array_of_double([1.25, 2.5, 3.75])
    assert_equal [1.25, 2.5, 3.75], double_pointer.read_array_of_double(3)
    double_pointer.write_double(5.5)
    assert_equal 5.5, double_pointer.read_double
  end

  def test_byte_and_string_accessors
    pointer = MemoryPointer.new(:char, 8)
    pointer.put_bytes(1, 'abcdef', 2, 3)
    assert_equal 'cde', pointer.get_bytes(1, 3)
    pointer.write_bytes('abcdef', 1)
    assert_equal 'bcdef', pointer.read_bytes(5)

    pointer.write_string('hello', 4)
    assert_equal 'hell', pointer.read_string(4)
    pointer.write_string_length('world', 3)
    assert_equal 'wor', pointer.get_string(0, 3)
  end

  def test_write_bytes_invalid_source_range
    pointer = MemoryPointer.new(:char, 8)
    pointer.write_bytes('........')
    assert_raise(RangeError) { pointer.put_bytes(0, 'abc', -1, 1) }
    assert_raise(RangeError) { pointer.write_bytes('abc', 2, 2) }
    assert_equal '........', pointer.read_bytes(8)
  end

  def test_write_string_invalid_length
    pointer = MemoryPointer.new(:char, 8)
    assert_raise(RangeError) { pointer.write_string('abc', 4) }
    assert_raise(RangeError) { pointer.write_string_length('abc', 4) }
    assert_raise(IndexError) { pointer.write_string('abc', -1) }
    assert_raise(IndexError) { pointer.write_string_length('abc', -1) }
  end

  def test_write_bytes_with_multibyte_string
    pointer = MemoryPointer.new(:char)
    pointer.write_bytes('éxy', 2, 1)
    assert_equal 'x', pointer.read_bytes(1)
  end

  def test_write_string_with_multibyte_string
    pointer = MemoryPointer.new(:char, 4)
    pointer.write_bytes('....')
    pointer.write_string('éxy', 2)
    assert_equal 'é..'.b, pointer.read_bytes(4)

    pointer.write_string_length('êxy', 2)
    assert_equal 'ê..'.b, pointer.read_bytes(4)
  end

  def test_read_string_stops_at_null
    pointer = MemoryPointer.new(:char, 8)
    pointer.write_bytes("abc\0tail")
    assert_equal 'abc', pointer.read_string
    assert_equal 'bc', pointer.get_string(1, 4)
    assert_equal "abc\0t", pointer.read_string(5)
  end

  def test_put_string_writes_null
    pointer = MemoryPointer.new(:char, 8)
    pointer.write_bytes('........')
    pointer.put_string(1, 'abc')
    assert_equal ".abc\0...", pointer.read_bytes(8)
    assert_raise(IndexError) { pointer.put_string(5, 'abc') }

    pointer.write_string('x')
    assert_equal "xabc\0...", pointer.read_bytes(8)
  end

  def test_pointer_read_bounds
    pointer = MemoryPointer.new(:char, 4)
    assert_raise(IndexError) { pointer.get_bytes(-1, 1) }
    assert_raise(IndexError) { pointer.read_bytes(-1) }
    assert_raise(IndexError) { pointer.get_string(2, 3) }
    assert_raise(IndexError) { pointer.get_int32(1) }
    assert_raise(IndexError) { pointer.read_array_of_float(2) }
    assert_raise(IndexError) { MemoryPointer.new(:char).read_pointer }
    assert_equal '', pointer.get_bytes(4, 0)
  end

  def test_pointer_write_bounds
    assert_raise(ArgumentError) { MemoryPointer.new(:int, -1) }
    pointer = MemoryPointer.new(:char, 4)
    pointer.write_bytes('abcd')
    assert_raise(IndexError) { pointer.put_bytes(-1, 'x') }
    assert_raise(IndexError) { pointer.write_string('abcde') }
    assert_raise(IndexError) { pointer.put_uint32(1, 1) }
    assert_raise(IndexError) { pointer.write_double(1.0) }
    assert_raise(IndexError) { pointer.write_array_of_int32([1, 2]) }
    assert_equal 'abcd', pointer.read_bytes(4)
  end

  def test_pointer_rejects_fractional_counts_and_byte_ranges
    assert_raise(ArgumentError) { MemoryPointer.new(:int, 1.5) }
    pointer = MemoryPointer.new(:int, 2)
    pointer.write_array_of_int([1, 2])
    assert_raise(TypeError) { pointer.read_array_of_int(1.5) }
    assert_raise(TypeError) { pointer.get_bytes(1.5, 1) }
    assert_raise(TypeError) { pointer.write_bytes('test', 0, 1.5) }
    assert_raise(RangeError) { pointer.write_bytes('test', 0.5) }
    assert_equal [1, 2], pointer.read_array_of_int(2)
  end

  def test_pointer_wrapping
    raw = Fiddle::Pointer.malloc(4, Fiddle::RUBY_FREE)
    pointer = MemoryPointer.new(:char, raw)
    pointer.write_bytes('ruby')
    assert_equal 'ruby', pointer.read_bytes(4)

    target = Fiddle::Pointer['target']
    holder = MemoryPointer.new(:pointer)
    holder.to_ptr[0, Fiddle::SIZEOF_VOIDP] = [target.to_i].pack('J')
    assert_equal target.to_i, holder.read_pointer.to_i
  end

  def test_boolean_callback
    values = []
    function = GRCommons::Fiddley::Function.new(:bool, [:bool]) do |value|
      values << value
      !value
    end
    callback = Fiddle::Function.new(function, [Fiddle::TYPE_INT], Fiddle::TYPE_INT)
    assert_equal 1, callback.call(0)
    assert_equal 0, callback.call(-1)
    assert_equal [false, true], values
  end

  def test_string_callback
    values = []
    function = GRCommons::Fiddley::Function.new(:void, [:string]) { |value| values << value }
    callback = Fiddle::Function.new(function, [Fiddle::TYPE_VOIDP], Fiddle::TYPE_VOID)
    callback.call('ruby')
    callback.call(nil)
    assert_equal ['ruby', nil], values
  end

  def test_function_wraps_a_fiddle_closure
    function = GRCommons::Fiddley::Function.new(:int, [:int]) { |value| value + 1 }
    assert_equal 42, function.call(41)
  end
end
