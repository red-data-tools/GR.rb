# frozen_string_literal: true

require_relative 'fiddley'

module GRCommons
  # This module provides functionality common to GR and GR3.
  module GRCommonUtils
    module_function

    def equal_length(*args)
      lengths = args.map(&:length)
      unless lengths.all? { |l| l == lengths[0] }
        raise ArgumentError,
              'Sequences must have same length.'
      end

      lengths[0]
    end

    # This constants is used in the test.
    SUPPORTED_TYPES = %i[uint8 uint16 int uint double float].freeze

    INQUIRY_TYPES = %i[int8 uint8 int16 uint16 int32 uint32 int64 uint64 int uint float double string pointer].freeze
    private_constant :INQUIRY_TYPES

    def uint8(data)
      return data.to_host.to_binary if narray?(data) && data.is_a?(Numo::UInt8)

      pack_checked_integers(data, :uint8, 0..0xff)
    end

    def uint16(data)
      return data.to_host.to_binary if narray?(data) && data.is_a?(Numo::UInt16)

      pack_checked_integers(data, :uint16, 0..0xffff)
    end

    # Use for indices and other integer values whose numeric value must be preserved.
    def checked_int(data)
      return data.to_host.to_binary if narray?(data) && data.is_a?(Numo::Int32)

      pack_checked_integers(data, :int32, (-(2**31))...(2**31))
    end

    # convert Ruby Array or NArray into packed string.
    def int(data)
      if narray?(data)
        Numo::Int32.cast(data.to_host).to_binary
      else
        Fiddley::Utils.array2str(:int32, data.to_a.flatten)
      end
    end

    # convert Ruby Array or NArray into packed string.
    def uint(data)
      if narray?(data)
        Numo::UInt32.cast(data.to_host).to_binary
      else
        Fiddley::Utils.array2str(:uint32, data.to_a.flatten)
      end
    end

    # convert Ruby Array or NArray into packed string.
    def double(data)
      if narray?(data)
        Numo::DFloat.cast(data.to_host).to_binary
      else
        Fiddley::Utils.array2str(:double, data.to_a.flatten)
      end
    end

    # convert Ruby Array or NArray into packed string.
    def float(data)
      if narray?(data)
        Numo::SFloat.cast(data.to_host).to_binary
      else
        Fiddley::Utils.array2str(:float, data.to_a.flatten)
      end
    end

    def pack_checked_integers(data, type, range)
      data = data.to_host if narray?(data)
      values = data.to_a.flatten
      integers = values.map do |value|
        unless value.is_a?(Integer) || (value.is_a?(Float) && value.finite? && value == value.to_i)
          raise ArgumentError, "Expected an integer for #{type}: #{value.inspect}"
        end
        raise RangeError, "Value is out of range for #{type}: #{value}" unless range.cover?(value)

        value.to_i
      end
      Fiddley::Utils.array2str(type, integers)
    end
    private_class_method :pack_checked_integers

    def inquiry_int(&block)
      inquiry(:int, &block)
    end

    def inquiry_uint(&block)
      inquiry(:uint, &block)
    end

    def inquiry_double(&block)
      inquiry(:double, &block)
    end

    def inquiry(types)
      multiple = types.is_a?(Array)
      unless multiple || types.is_a?(Hash) || types.is_a?(Symbol)
        raise ArgumentError, 'Expected a type, an array descriptor, or a list of descriptors'
      end

      descriptors = (multiple ? types : [types]).map { |descriptor| inquiry_type(descriptor) }
      pointers = descriptors.map { |type, count, _| Fiddley::MemoryPointer.new(type, count || 1) }
      yield(*pointers)
      values = pointers.zip(descriptors).map { |pointer, (_, count, reader)| read_inquiry_value(pointer, count, reader) }
      multiple ? values : values.first
    end

    def create_ffi_pointer(descriptor)
      type, count, = inquiry_type(descriptor)
      Fiddley::MemoryPointer.new(type, count || 1)
    end

    def read_ffi_pointer(pointer, descriptor)
      _, count, reader = inquiry_type(descriptor)
      read_inquiry_value(pointer, count, reader)
    end

    def read_inquiry_value(pointer, count, reader)
      count ? pointer.public_send(reader, count) : pointer.public_send(reader)
    end
    private_class_method :read_inquiry_value

    def inquiry_type(descriptor)
      if descriptor.is_a?(Hash)
        unless descriptor.size == 1
          raise ArgumentError, 'Expected one type and element count per array descriptor'
        end

        type, count = descriptor.first
        unless count.is_a?(Integer) && count >= 0
          raise ArgumentError, 'Expected a non-negative integer element count'
        end
        reader = "read_array_of_#{type}"
      else
        type = descriptor
        reader = "read_#{type}"
      end

      unless INQUIRY_TYPES.include?(type) && Fiddley::MemoryPointer.public_method_defined?(reader)
        raise ArgumentError, "Unsupported inquiry descriptor: #{descriptor.inspect}"
      end

      [type, count, reader]
    end
    private_class_method :inquiry_type

    def narray?(data)
      defined?(Numo::NArray) && data.is_a?(Numo::NArray)
    end
  end
end
