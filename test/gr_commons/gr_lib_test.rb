# frozen_string_literal: true

require_relative '../test_helper'
require_relative '../../lib/gr_commons/gr_commons'
require 'fileutils'
require 'stringio'
require 'tmpdir'

class GRCommonsGRLibTest < Test::Unit::TestCase
  def test_default_lib_names
    expected =
      case RbConfig::CONFIG['host_os']
      when /mswin|msys|mingw|cygwin|bccwin|wince|emc/
        ['libGR.dll']
      when /darwin|mac os/
        ['libGR.dylib', 'libGR.so']
      else
        ['libGR.so']
      end

    assert_equal expected, GRCommons::GRLib.default_lib_names('gr')
  end

  def test_load_library
    original_grdir = ENV['GRDIR']
    Dir.mktmpdir do |dir|
      lib_path = File.join(dir, 'libGR.so')
      FileUtils.touch(lib_path)
      mod = Module.new do
        class << self
          attr_accessor :ffi_lib
        end
      end

      ENV['GRDIR'] = dir
      GRCommons::GRLib.load_library(
        mod,
        pkg_name: 'gr',
        lib_names: ['libGR.so'].freeze,
        not_found_error: RuntimeError
      )

      assert_equal File.realpath(lib_path), File.realpath(mod.ffi_lib)
    end
  ensure
    ENV['GRDIR'] = original_grdir
  end

  def test_pkg_config_prefers_existing_sopath_and_falls_back_to_libdir
    original_pkg_config_path = ENV['PKG_CONFIG_PATH']
    Dir.mktmpdir do |dir|
      ENV['PKG_CONFIG_PATH'] = dir
      lib_name = 'libgr_lib_test.so'
      fallback = File.join(dir, lib_name)
      explicit = File.join(dir, 'libgr_lib_test.so.1')
      FileUtils.touch [fallback, explicit]

      write_package_config(dir, 'gr-lib-existing-sopath', sopath: explicit)
      write_package_config(dir, 'gr-lib-no-sopath')
      write_package_config(dir, 'gr-lib-stale-sopath', sopath: File.join(dir, 'missing.so'))

      library = GRCommons::GRLib
      assert_equal explicit, library.pkg_config_search(lib_name, 'gr-lib-existing-sopath')
      assert_equal fallback, library.pkg_config_search(lib_name, 'gr-lib-no-sopath')
      assert_equal fallback, library.pkg_config_search(lib_name, 'gr-lib-stale-sopath')
      assert_nil library.pkg_config_search('missing.so', 'gr-lib-stale-sopath')
    end
  ensure
    ENV['PKG_CONFIG_PATH'] = original_pkg_config_path
  end

  def test_recursive_search
    assert_kind_of String,
                   GRCommons::GRLib.recursive_search(
                     'gr.rb',
                     File.expand_path('../../lib', __dir__)
                   )
  end

  def test_recursive_search_with_another_threads_chdir
    lib_dir = File.expand_path('../../lib', __dir__)
    Dir.mktmpdir do |dir|
      Dir.chdir(dir) do
        expected = File.join(lib_dir, 'gr.rb')
        actual = Thread.new { GRCommons::GRLib.recursive_search('gr.rb', lib_dir) }.value
        assert_equal expected, actual
      end
    end
  end

  def test_recursive_search_multiple_hit
    original_stderr = $stderr
    $stderr = StringIO.new
    assert_kind_of String,
                   GRCommons::GRLib.recursive_search(
                     'ffi.rb',
                     File.expand_path('../../lib', __dir__)
                   )
    assert_equal "More than one file found: [\"gr/ffi.rb\", \"gr3/ffi.rb\", \"grm/ffi.rb\"]\n", $stderr.string
  ensure
    $stderr = original_stderr
  end

  def test_recursive_search_not_found
    assert_equal nil,
                 GRCommons::GRLib.recursive_search(
                   'jheinen.jl',
                   File.expand_path('../../lib', __dir__)
                 )
  end

  private

  def write_package_config(dir, name, sopath: nil)
    contents = <<~PC
      libdir=#{dir}
      Name: #{name}
      Description: GR library search test
      Version: 1
    PC
    contents = "sopath=#{sopath}\n#{contents}" if sopath
    File.write(File.join(dir, "#{name}.pc"), contents)
  end
end
