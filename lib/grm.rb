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
  require_relative 'grm/args'

  # `inquiry` methods etc. are defined here.
  extend GRCommons::GRCommonUtils

  extend GRMBase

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
