# frozen_string_literal: true

# This script was created primarily for debugging purposes.
# Note: This script should be isolated.
# It should not be loaded when gr_commons/gr_commons is loaded.

require 'logger'
require 'pp'

module GRCommons
  # Convenience class methods

  class << self
    # Create a new GRLogger
    # @param out [String]
    # @return [GRLogger]
    # @example
    #   require 'gr_commons/gr_logger'
    #   GRCommons.gr_log("log.txt")

    def gr_log(out = $stderr)
      GRCommons::GRLogger.new(out)
    end

    # Return the last created GRLogger
    # @return [GRLogger]

    def gr_logger
      GRCommons::GRLogger.logger
    end
  end

  # If GR.rb call native functions of the GR framework,
  # it will be recorded in the log file.
  #
  # @note Mainly used by developers for debugging.
  #
  # = How it works
  # An inspector prepended to each FFI module logs native function calls.
  #
  # @example
  #   require 'gr_commons/gr_logger'
  #   GRCommons::GRLogger.new("log.txt")

  class GRLogger < Logger
    # Return the last created GRLogger

    def self.logger
      @@logger ||= GRCommons::GRLogger.new
    end

    def self.attach(ffi, *methods)
      inspector = ffi.instance_variable_get(:@gr_log_inspector)
      unless inspector
        inspector = Module.new
        ffi.singleton_class.prepend(inspector)
        ffi.instance_variable_set(:@gr_log_inspector, inspector)
      end

      methods.each do |name|
        next if inspector.method_defined?(name)

        inspector.define_method(name) do |*args|
          GRCommons.gr_logger.info { "#{ffi.name}.#{name}\n#{args.pretty_inspect}\n" }
          super(*args)
        end
      end
    end

    def initialize(out = $stderr)
      super(out, level: :info)
      @@logger = self
    end
  end
end

%i[GR GR3 GRM].each do |name|
  next unless Object.const_defined?(name, false)

  library = Object.const_get(name, false)
  next unless library.const_defined?(:FFI, false)

  ffi = library.const_get(:FFI, false)
  GRCommons::GRLogger.attach(ffi, *ffi.ffi_methods) if ffi.respond_to?(:ffi_methods)
end
