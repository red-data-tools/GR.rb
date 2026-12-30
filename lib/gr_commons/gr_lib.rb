# frozen_string_literal: true

require 'pkg-config'
require 'rbconfig'

module GRCommons
  # This module helps GR, GR3 and GRM to search the shared library.
  #
  # The order of priority:
  # 1. RubyInstaller ( for Windows only )
  # 2. Environment variable GRDIR
  # 3. pkg-config : https://github.com/ruby-gnome/pkg-config
  # The following packages (should) support pkg-config.
  # - Linux
  #   - Red Data Tools https://github.com/red-data-tools/packages.red-data-tools.org
  #     - libgr-dev
  #     - libgr3-dev
  #     - libgrm-dev
  # - Mac
  #   - Homebrew https://github.com/Homebrew/homebrew-core
  #     - libgr
  # - Windows
  #   - MinGW https://github.com/msys2/MINGW-packages
  #     - mingw-w64-gr
  module GRLib
    class << self
      # Check if using RubyInstaller or not.
      def ruby_installer?
        Object.const_defined?(:RubyInstaller)
      end

      # Return the directory path from the GRDIR environment variable.
      def get_grdir_from_env(lib_names)
        return nil unless ENV['GRDIR']
        return ENV['GRDIR'] if Dir.exist?(ENV['GRDIR'])

        warn "#{lib_names} : Dir GRDIR=#{ENV['GRDIR']} not found." # return nil
      end

      # Return default shared library names for a GR package.
      def default_lib_names(pkg_name)
        lib_base = "lib#{pkg_name.upcase}"
        case RbConfig::CONFIG['host_os']
        when /mswin|msys|mingw|cygwin|bccwin|wince|emc/
          ["#{lib_base}.dll"]
        when /darwin|mac os/
          ENV['GKS_WSTYPE'] ||= 'gksqt'
          ["#{lib_base}.dylib", "#{lib_base}.so"]
        else
          ["#{lib_base}.so"]
        end
      end

      # Search the shared library and assign it to the given module.
      def load_library(mod, pkg_name:, lib_names: nil, not_found_error: LoadError)
        lib_names ||= default_lib_names(pkg_name)
        lib_path = search(lib_names, pkg_name)

        raise not_found_error, "#{lib_names} not found" if lib_path.nil?

        mod.ffi_lib = lib_path
      end

      # Search the shared library.
      # @note This method does not detect the Operating System.
      #
      # @param lib_names [Array] The actual file name of the shared library.
      # @param pkg_name [String] The package name to be used when searching with pkg-config
      def search(lib_names, pkg_name)
        # ENV['GRDIR']
        # Verify that the directory exists.
        grdir = get_grdir_from_env(lib_names)

        # Windows + RubyInstaller
        if ruby_installer?
          grdir ||= File.join(RubyInstaller::Runtime.msys2_installation.msys_path,
                              RubyInstaller::Runtime.msys2_installation.mingwarch)
        end

        # Search grdir
        if grdir
          lib_path = lib_names.lazy.map do |lib_name|
            recursive_search(lib_name, grdir)
          end.find(&:itself)
        end

        # Search with pkg-config
        lib_path ||= lib_names.lazy.map do |lib_name|
          pkg_config_search(lib_name, pkg_name)
        end.find(&:itself)

        # Windows + RubyInstaller
        if ruby_installer? && lib_path
          RubyInstaller::Runtime.add_dll_directory(File.dirname(lib_path))
          # FIXME: Where should I write this code?
          ENV['GKS_FONTPATH'] ||= grdir
        end

        lib_path
      end

      # Recursive file search in directories
      # @param name [String] File to search for
      # @param base_dir [String] Directory to search
      # @return path [String, NilClass] Returns the first path found.
      #                                 If not found, nil is returned.
      def recursive_search(name, base_dir)
        base_dir = File.expand_path(base_dir)
        escaped_name = name.gsub(/[\\*?\[\]{}]/) { |character| "\\#{character}" }
        paths = Dir.glob("**/#{escaped_name}", base: base_dir).select do |path|
          File.file?(File.join(base_dir, path))
        end.sort
        warn "More than one file found: #{paths}" if paths.size > 1
        path = paths.first
        File.join(base_dir, path) if path
      end

      # Use pkg-config to search for shared libraries
      def pkg_config_search(lib_name, pkg_name)
        sopath = PKGConfig.variable(pkg_name, 'sopath')
        return sopath if sopath && File.file?(sopath)

        libdir = PKGConfig.variable(pkg_name, 'libdir')
        return if libdir.nil? || libdir.empty?

        candidate = File.join(libdir, lib_name)
        candidate if File.file?(candidate)
      rescue PackageConfig::NotFoundError => e
        warn "#{e.message} Cannot find #{lib_name}. "
      end
    end
  end
end
