# frozen_string_literal: true

require 'fiddle/import'

module GRCommons
  # Fiddley v0.0.8 - Ruby-FFI compatible API layer for Fiddle
  # https://github.com/unak/fiddley
  #
  # Copyright (c) 2017 NAKAMURA Usaku usa@garbagecollect.jp
  #
  # Released under the 2-Clause BSD License.
  #
  # NOTE: This module is only part of the original code.
  # kojix2 adds, deletes, and modifies several methods.
  module Fiddley
    # NOTE: GR.rb supports 2.5 +. Unpack 1 does not work under 2.3.

    module Utils
      # assumes short = 16bit, int = 32bit, long long = 64bit
      SIZET_FORMAT = Fiddle::SIZEOF_SIZE_T == Fiddle::SIZEOF_LONG ? 'L!*' : 'Q*'
      SIZET_TYPE = Fiddle::SIZEOF_VOIDP == Fiddle::SIZEOF_LONG ? 'unsigned long' : 'unsigned long long'

      module_function

      def type2size(type)
        case type
        when :char, :uchar, :int8, :uint8
          Fiddle::SIZEOF_CHAR
        when :short, :ushort, :int16, :uint16
          Fiddle::SIZEOF_SHORT
        when :int, :uint, :int32, :uint32, :bool
          Fiddle::SIZEOF_INT
        when :long, :ulong
          Fiddle::SIZEOF_LONG
        when :int64, :uint64, :long_long, :ulong_long
          Fiddle::SIZEOF_LONG_LONG
        when :float
          Fiddle::SIZEOF_FLOAT
        when :double
          Fiddle::SIZEOF_DOUBLE
        when :size_t
          Fiddle::SIZEOF_SIZE_T
        when :string, :pointer
          Fiddle::SIZEOF_VOIDP
        else
          raise "unknown type #{type}"
        end
      end

      # `type2offset_size` is not used in GR.rb, so deleted.

      # `str2value` is not used in GR.rb, so deleted.

      # added
      def str2array(type, str)
        case type
        when :char, :int8
          str.unpack('c*')
        when :uchar, :uint8
          str.unpack('C*')
        when :short, :int16
          str.unpack('s*')
        when :ushort, :uint16
          str.unpack('S*')
        when :int32
          str.unpack('l*')
        when :uint32
          str.unpack('L*')
        when :int
          str.unpack('i!*')
        when :uint
          str.unpack('I!*')
        when :bool
          str.unpack('i!*').map { |value| value != 0 }
        when :long
          str.unpack('l!*')
        when :ulong
          str.unpack('L!*')
        when :long_long, :int64
          str.unpack('q*')
        when :ulong_long, :uint64
          str.unpack('Q*')
        when :size_t
          str.unpack(SIZET_FORMAT)
        when :float
          str.unpack('f*')
        when :double
          str.unpack('d*')
        when :string
          pointers = str.instance_variable_get(:@fiddley_pointers)
          if pointers
            entries = str.unpack('J*').zip(pointers)
            if entries.all? { |address, pointer| address.zero? || pointer&.to_i == address }
              return entries.map { |address, pointer| pointer.to_s unless address.zero? }
            end
          end
          str.unpack('p*')
        when :pointer
          pointers = str.instance_variable_get(:@fiddley_pointers) || []
          str.unpack('J*').map.with_index do |address, index|
            pointer = pointers[index]
            pointer&.to_i == address ? pointer : Fiddle::Pointer.new(address)
          end
        else
          raise "unknown type #{type}"
        end
      end

      # `value2str` is not used in GR.rb, so deleted.

      # added
      def array2str(type, arr)
        case type
        when :char, :int8
          arr.pack('c*')
        when :uchar, :uint8
          arr.pack('C*')
        when :short, :int16
          arr.pack('s*')
        when :ushort, :uint16
          arr.pack('S*')
        when :int32
          arr.pack('l*')
        when :uint32
          arr.pack('L*')
        when :int
          arr.pack('i!*')
        when :uint
          arr.pack('I!*')
        when :bool
          Array(arr).map { |value| value ? 1 : 0 }.pack('i!*')
        when :long
          arr.pack('l!*')
        when :ulong
          arr.pack('L!*')
        when :long_long, :int64
          arr.pack('q*')
        when :ulong_long, :uint64
          arr.pack('Q*')
        when :size_t
          arr.pack(SIZET_FORMAT)
        when :float
          arr.pack('f*')
        when :double
          arr.pack('d*')
        when :string
          bytes = arr.pack('p*')
          # A duplicate keeps Ruby's associated strings alive without a reference cycle.
          owner = bytes.dup
          pointers = bytes.unpack('J*').map do |address|
            next Fiddle::NULL if address.zero?

            pointer = Fiddle::Pointer.new(address)
            pointer.instance_variable_set(:@fiddley_owner, owner)
            pointer
          end
          bytes.instance_variable_set(:@fiddley_pointers, pointers)
          bytes
        when :pointer
          pointers = arr.map do |value|
            case value
            when Fiddle::Pointer then value
            when nil then Fiddle::NULL
            else Fiddle::Pointer[value]
            end
          end
          bytes = pointers.map(&:to_i).pack('J*')
          # Keep the pointers and their backing memory alive while the buffer is in use.
          bytes.instance_variable_set(:@fiddley_pointers, pointers)
          bytes
        else
          raise "unknown type #{type}"
        end
      end

      # `type2str` is not used in GR.rb, so deleted.

      def type2type(type)
        case type
        when :char, :int8
          Fiddle::TYPE_CHAR
        when :uchar, :uint8
          -Fiddle::TYPE_CHAR
        when :short, :int16
          Fiddle::TYPE_SHORT
        when :ushort, :uint16
          -Fiddle::TYPE_SHORT
        when :int, :int32
          Fiddle::TYPE_INT
        when :uint, :uint32
          -Fiddle::TYPE_INT
        when :bool
          Fiddle::TYPE_INT
        when :long
          Fiddle::TYPE_LONG
        when :ulong
          -Fiddle::TYPE_LONG
        when :long_long, :int64
          Fiddle::TYPE_LONG_LONG
        when :ulong_long, :uint64
          -Fiddle::TYPE_LONG_LONG
        when :float
          Fiddle::TYPE_FLOAT
        when :double
          Fiddle::TYPE_DOUBLE
        when :size_t
          Fiddle::TYPE_SIZE_T
        when :string, :pointer
          Fiddle::TYPE_VOIDP
        when :void
          Fiddle::TYPE_VOID
        else
          raise "unknown type #{type}"
        end
      end
    end

    class MemoryPointer
      include Fiddley::Utils

      def initialize(type, num = 1)
        if num.is_a?(Fiddle::Pointer)
          @ptr = num
          @size = @ptr.size
        else
          unless num.is_a?(Integer) && num >= 0
            raise ArgumentError, 'Expected a non-negative integer element count'
          end

          @size = type2size(type) * num
          @ptr = Fiddle::Pointer.malloc(@size, Fiddle::RUBY_FREE)
        end

        if %i[string pointer].include?(type)
          @pointer_references = @ptr.instance_variable_get(:@fiddley_references) || {}
          @ptr.instance_variable_set(:@fiddley_references, @pointer_references)
        end
      end

      attr_reader :size

      def to_ptr
        @ptr
      end

      def address
        @ptr.to_i
      end

      { 8 => 'c', 16 => 's', 32 => 'l', 64 => 'q' }.each do |bits, form|
        bytes = bits / 8

        define_method("put_int#{bits}") do |offset, val|
          put_bytes(offset, [val].pack(form))
        end

        define_method("write_int#{bits}") do |val|
          __send__("put_int#{bits}", 0, val)
        end

        define_method("put_array_of_int#{bits}") do |offset, ary|
          put_bytes(offset, ary.pack("#{form}*"))
        end

        define_method("write_array_of_int#{bits}") do |ary|
          __send__("put_array_of_int#{bits}", 0, ary)
        end

        define_method("get_int#{bits}") do |offset|
          get_bytes(offset, bytes).unpack1(form)
        end

        define_method("read_int#{bits}") do
          __send__("get_int#{bits}", 0)
        end

        define_method("get_array_of_int#{bits}") do |offset, num|
          get_bytes(offset, bytes * num).unpack("#{form}*")
        end

        define_method("read_array_of_int#{bits}") do |num|
          __send__("get_array_of_int#{bits}", 0, num)
        end

        form2 = form.upcase

        define_method("put_uint#{bits}") do |offset, val|
          put_bytes(offset, [val].pack(form2))
        end

        define_method("write_uint#{bits}") do |val|
          __send__("put_uint#{bits}", 0, val)
        end

        define_method("put_array_of_uint#{bits}") do |offset, ary|
          put_bytes(offset, ary.pack("#{form2}*"))
        end

        define_method("write_array_of_uint#{bits}") do |ary|
          __send__("put_array_of_uint#{bits}", 0, ary)
        end

        define_method("get_uint#{bits}") do |offset|
          get_bytes(offset, bytes).unpack1(form2)
        end

        define_method("read_uint#{bits}") do
          __send__("get_uint#{bits}", 0)
        end

        define_method("get_array_of_uint#{bits}") do |offset, num|
          get_bytes(offset, bytes * num).unpack("#{form2}*")
        end

        define_method("read_array_of_uint#{bits}") do |num|
          __send__("get_array_of_uint#{bits}", 0, num)
        end
      end

      # added
      define_method('put_double') do |offset, val|
        put_bytes(offset, [val].pack('d'))
      end

      # added
      define_method('put_float') do |offset, val|
        put_bytes(offset, [val].pack('f'))
      end

      # added
      define_method('write_double') do |val|
        __send__('put_double', 0, val)
      end

      # added
      define_method('write_float') do |val|
        __send__('put_float', 0, val)
      end

      # added
      define_method('put_array_of_double') do |offset, ary|
        put_bytes(offset, ary.pack('d*'))
      end

      # added
      define_method('write_array_of_double') do |ary|
        __send__('put_array_of_double', 0, ary)
      end

      # added
      define_method('put_array_of_float') do |offset, ary|
        put_bytes(offset, ary.pack('f*'))
      end

      # added
      define_method('write_array_of_float') do |ary|
        __send__('put_array_of_float', 0, ary)
      end

      # added
      define_method('get_double') do |offset|
        get_bytes(offset, 8).unpack1('d')
      end

      # added
      define_method('read_double') do
        __send__('get_double', 0)
      end

      # added
      define_method('get_float') do |offset|
        get_bytes(offset, 4).unpack1('f')
      end

      # added
      define_method('read_float') do
        __send__('get_float', 0)
      end

      # added
      define_method('get_array_of_double') do |offset, num|
        get_bytes(offset, 8 * num).unpack('d*')
      end

      # added
      define_method('get_array_of_float') do |offset, num|
        get_bytes(offset, 4 * num).unpack('f*')
      end

      # added
      define_method('read_array_of_double') do |num|
        __send__('get_array_of_double', 0, num)
      end

      # added
      define_method('read_array_of_float') do |num|
        __send__('get_array_of_float', 0, num)
      end

      def put_bytes(offset, str, idx = 0, len = nil)
        unless idx.is_a?(Integer) && idx.between?(0, str.bytesize)
          raise RangeError, 'string byte offset out of bounds'
        end

        len = str.bytesize - idx if len.nil?
        check_bounds(offset, len)
        raise RangeError, 'string byte range out of bounds' if idx + len > str.bytesize

        bytes = idx.zero? && len == str.bytesize ? str : str.byteslice(idx, len)
        @ptr[offset, len] = bytes
        if @pointer_references
          # Preserve the associations of strings packed by Ruby's 'p' directive.
          @packed_array = bytes.dup if len == @size
          update_pointer_references(offset, str, idx, len) if len.positive?
        end
        bytes
      end

      def write_bytes(str, idx = 0, len = nil)
        put_bytes(0, str, idx, len)
      end

      def get_bytes(offset, len)
        check_bounds(offset, len)
        bytes = @ptr[offset, len]
        bytes = @packed_array.dup if @packed_array == bytes
        if @pointer_references && !@pointer_references.empty?
          width = Fiddle::SIZEOF_VOIDP
          pointers = Array.new(len / width) { |index| @pointer_references[offset + index * width] }
          bytes.instance_variable_set(:@fiddley_pointers, pointers)
        end
        bytes
      end

      def read_bytes(len)
        get_bytes(0, len)
      end

      def put_string(offset, str)
        put_bytes(offset, str.b + "\0")
        str
      end

      def write_string(str, len = nil)
        write_bytes(str, 0, len)
      end

      def write_string_length(str, len)
        write_bytes(str, 0, len)
      end

      def get_string(offset, len = nil)
        get_bytes(offset, len || @size - offset).partition("\0").first
      end

      def read_string(len = nil)
        len ? read_bytes(len) : get_string(0)
      end

      # Each non-NULL entry must point to a live, NUL-terminated C string.
      def read_array_of_string(num = nil)
        len = num ? num * Fiddle::SIZEOF_VOIDP : @size
        pointers = str2array(:pointer, read_bytes(len))
        pointers = pointers.take_while { |ptr| !ptr.null? } unless num
        pointers.map { |ptr| ptr.null? ? nil : ptr.to_s }
      end

      # added
      # NOTE: Return Fiddle::Pointer. Not MemoryPointer.
      def read_pointer
        str2array(:pointer, read_bytes(Fiddle::SIZEOF_VOIDP)).first
      end

      alias put_int put_int32
      alias write_int write_int32
      alias get_int get_int32
      alias read_int read_int32
      alias write_array_of_int write_array_of_int32 # added
      alias read_array_of_int read_array_of_int32 # added

      alias put_uint put_uint32
      alias write_uint write_uint32
      alias get_uint get_uint32
      alias read_uint read_uint32
      alias write_array_of_uint write_array_of_uint32 # added
      alias read_array_of_uint read_array_of_uint32 # added

      private

      def update_pointer_references(offset, str, idx, len)
        width = Fiddle::SIZEOF_VOIDP
        @pointer_references.delete_if do |start, pointer|
          start < offset + len && offset < start + width && @ptr[start, width].unpack1('J') != pointer.to_i
        end
        pointers = str.instance_variable_get(:@fiddley_pointers)
        return unless pointers

        first = (idx + width - 1) / width
        last = (idx + len) / width
        (first...last).each do |index|
          pointer = pointers[index]
          @pointer_references[offset + index * width - idx] = pointer if pointer
        end
      end

      def check_bounds(offset, len)
        unless offset.is_a?(Integer) && len.is_a?(Integer)
          raise TypeError, 'Expected an integer byte offset and length'
        end

        return if offset >= 0 && len >= 0 && offset + len <= @size

        raise IndexError, "offset #{offset} and length #{len} exceed pointer bounds (#{@size} bytes)"
      end
    end

    class Function < Fiddle::Closure::BlockCaller
      include Fiddley::Utils

      def initialize(ret, params, &blk)
        params = params.dup
        super(type2type(ret), params.map { |type| type2type(type) }) do |*args|
          params.each_with_index do |type, i|
            value = args[i]
            case type
            when :bool
              args[i] = !value.zero? if value.is_a?(Integer)
            when :string
              args[i] = value.null? ? nil : value.to_s if value.is_a?(Fiddle::Pointer)
            end
          end

          result = blk.call(*args)
          next result if ret != :bool || result.is_a?(Integer)

          result ? 1 : 0
        end
      end
    end
  end
end
