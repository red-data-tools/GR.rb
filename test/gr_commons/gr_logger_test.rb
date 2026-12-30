# frozen_string_literal: true

require_relative '../test_helper'
require 'open3'
require 'rbconfig'

class GRCommonsGRLoggerTest < Test::Unit::TestCase
  def test_logger_can_load_before_the_native_bindings
    check_logging(<<~RUBY)
      require 'gr/version'
      require 'gr_commons/gr_logger'
      require 'gr'
      require 'gr3'
      require 'grm'
    RUBY
  end

  def test_logger_can_load_after_the_native_bindings
    check_logging(<<~RUBY)
      require 'gr'
      require 'gr3'
      require 'grm'
      require 'gr_commons/gr_logger'
    RUBY
  end

  private

  def check_logging(requires)
    script = requires + <<~RUBY
      require 'stringio'
      io = StringIO.new
      GRCommons.gr_log(io)
      GR::FFI.gr_version
      GR3::FFI.gr3_geterrorstring(0)
      GRM::FFI.grm_args_delete(GRM::FFI.grm_args_new)
      puts io.string
    RUBY
    lib = File.expand_path('../../lib', __dir__)
    output, errors, status = Open3.capture3(RbConfig.ruby, '-I', lib, '-e', script)
    assert_predicate status, :success?, errors
    %w[GR::FFI.gr_version GR3::FFI.gr3_geterrorstring GRM::FFI.grm_args_new GRM::FFI.grm_args_delete].each do |name|
      assert_equal 1, output.scan(name).length, output
    end
  end
end
