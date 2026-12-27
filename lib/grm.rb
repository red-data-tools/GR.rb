# frozen_string_literal: true

# Check Fiddle version.
require 'fiddle'

# Check if fiddle supports variadic arguments.
# Fiddle is a standard Gem and may not have VERSION constant.
if !Fiddle.const_defined?(:VERSION) ||
   (Gem::Version.new(Fiddle::VERSION) <= Gem::Version.new('1.0.0'))
  raise LoadError, <<~MSG
    Failed to load GRM module
    Fiddle 1.0.1 or higher is required to run GRM.
    See https://github.com/ruby/fiddle
  MSG
end

module GRM
  class Error < StandardError; end

  class NotFoundError < Error; end

  class << self
    attr_accessor :ffi_lib
  end

  require_relative 'gr_commons/gr_commons'

  # Platforms |  path
  # Windows   |  bin/libGRM.dll
  # MacOSX    |  lib/libGRM.dylib ( <= v0.53.0 .so)
  # Ubuntu    |  lib/libGRM.so
  # On Windows + RubyInstaller,
  # the environment variable GKS_FONTPATH will be set.
  GRCommons::GRLib.load_library(self, pkg_name: 'grm', not_found_error: NotFoundError)

  require_relative 'grm/version'
  require_relative 'grm/ffi'
  require_relative 'grm/grmbase'

  # `inquiry` methods etc. are defined here.
  extend GRCommons::GRCommonUtils

  # `XXX` is the default type in GR.
  # A Ruby array or NArray passed to GR method is automatically converted to
  # a Fiddley::MemoryPointer in the GRBase class.
  extend GRMBase

  class Args
    class << self
      def try_convert(value)
        case value
        when Hash
          new(**value)
        end
      end
    end

    def initialize(**args)
      @args = GRM.args_new
      @args.free = FFI['grm_args_delete']
      @references = []
      args.each do |key, value|
        push(key, value)
      end
    end

    def push(key, value)
      key = key.to_s if key.is_a?(Symbol)

      if defined?(Numo::NArray) && value.is_a?(Numo::NArray)
        unless (1..2).cover?(value.ndim)
          raise ArgumentError, "Numo::NArray with dimension > 2 is not supported for key '#{key}'"
        end
        value = value.to_a
      end

      case value
      when String
        GRM.args_push(@args, key, 's', :const_string, value)
      when Integer
        GRM.args_push(@args, key, 'i', :int, value)
      when Float
        GRM.args_push(@args, key, 'd', :double, value)
      when TrueClass, FalseClass
        GRM.args_push(@args, key, 'i', :int, value ? 1 : 0)
      when Array
        push_array(key, value)
      when Args, Hash
        child = value.is_a?(Args) ? value : Args.new(**value)
        @references << child
        GRM.args_push(@args, key, 'a', :voidp, child.address)
        child.to_gr.free = nil
      else
        raise TypeError, "Unsupported value for key '#{key}': #{value.class}"
      end
    end

    def clear
      GRM.args_clear(@args)
      @references.clear
    end

    def address
      @args.to_i
    end

    def to_gr
      @args
    end

    private

    def push_array(key, values)
      raise ArgumentError, "Array value for key '#{key}' cannot be empty" if values.empty?

      case values.first
      when Array
        push_matrix(key, values)
      when Integer, Float
        validate_numbers(key, values)
        push_numbers(key, values)
      when String
        raise ArgumentError, "Expected strings for key '#{key}'" unless values.all?(String)

        @references.concat(values)
        push_buffer(key, 'nS', values.size, values.map { |v| Fiddle::Pointer[v].to_i }.pack('J*'))
      when Args, Hash
        unless values.all? { |v| v.is_a?(Args) || v.is_a?(Hash) }
          raise ArgumentError, "Expected argument containers for key '#{key}'"
        end

        children = values.map { |v| v.is_a?(Args) ? v : Args.new(**v) }
        @references.concat(children)
        push_buffer(key, 'nA', children.size, children.map(&:address).pack('J*'))
        children.each { |child| child.to_gr.free = nil }
      else
        raise ArgumentError, "Unsupported array elements for key '#{key}'"
      end
    end

    def push_matrix(key, rows)
      cols = rows.first.size
      unless rows.all? { |row| row.is_a?(Array) && row.size == cols }
        raise ArgumentError, "All rows in 2D array for key '#{key}' must have the same length"
      end

      push(key, rows.flatten(1))
      push("#{key}_dims", [cols, rows.size])
    end

    def validate_numbers(key, values)
      return if values.all? { |v| v.is_a?(Integer) || v.is_a?(Float) }

      raise ArgumentError, "Expected numeric values for key '#{key}'"
    end

    def push_numbers(key, values)
      if values.all?(Integer)
        push_buffer(key, 'nI', values.size, values.pack('i*'))
      else
        push_buffer(key, 'nD', values.size, values.pack('d*'))
      end
    end

    def push_buffer(key, format, count, packed)
      @references << packed
      GRM.args_push(@args, key, format, :int, count, :voidp, packed)
    end
  end

  class << self
    def merge(args = nil)
      args = Args.try_convert(args) || args
      super(args)
    end

    def merge_extended(args = nil, hold = 0, identificator = nil)
      args = Args.try_convert(args) || args
      super(args, hold, identificator)
    end

    def merge_hold(args = nil)
      args = Args.try_convert(args) || args
      super(args)
    end

    def merge_named(args = nil, identificator = nil)
      args = Args.try_convert(args) || args
      super(args, identificator)
    end

    def plot(args = nil)
      args = Args.try_convert(args) || args
      super(args)
    end

    def export(file_path, export_xml = 0)
      super(file_path, export_xml)
    end
  end
end
