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
    # GRM's plot.cxx specifies the numeric formats in key_to_formats and
    # in the individual plot functions. Some keys accept several formats.
    DOUBLE_KEYS = %w[
      abs_height abs_width alpha aspect_ratio bar_width bin_width border_width char_height
      connection_threshold d_max d_min edge_width isovalue line_width marker_size new_tick_value
      rel_height rel_width rotation tick_length tick_width tilt transparency y_line_pos
    ].freeze
    DOUBLE_ARRAY_KEYS = %w[
      absolute bin_edges bins c_lim c_range cell color_rgb_values int_limits_high int_limits_low
      marker_type r r_lim r_range relative spin_x spin_y spin_z subplot theta_data_lim theta_lim theta_range
      u v viewport weights x x_lim x_range y y_lim y_range z z_lim z_range
    ].freeze
    COLOR_KEYS = %w[background_color bar_color border_color edge_color foreground_color line_color marker_color].freeze
    INTEGER_KEYS = %w[
      adjust_x_lim adjust_y_lim adjust_z_lim algorithm angle_ticks append_plots clear
      clip_negative col col_span colormap consecutive_colorbars downwards_cap_color draw_edges error_bar_color
      error_bar_style face_color fill_int_style fill_style fit_parents_height fit_parents_width font font_precision
      hold_plots keep_aspect_ratio keep_radii_axes levels line_type location major_h marker_type num_bins
      only_square_aspect_ratio plot_id r_log radius_kind resample_method row row_span scale scientific_format
      series_id spin_style stairs subplot_id text_align_horizontal text_align_vertical theta_flip theta_log
      tick_color tick_is_major tick_label_color timestamp transformation update upwards_cap_color use_gr3
      use_grplot_changes world_coordinates x_bins x_flip x_grid x_ind x_log y_bins y_flip y_grid y_ind
      y_log z_flip z_grid z_log
    ].freeze
    INTEGER_ARRAY_KEYS = %w[c_dims col col_span fit_parents_height fit_parents_width join_plots row row_span z_dims].freeze
    INT_MAX = (1 << (8 * Fiddle::SIZEOF_INT - 1)) - 1
    INT_RANGE = (-INT_MAX - 1..INT_MAX).freeze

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
      # Resolve the series format before packing c, regardless of keyword order.
      @kind = (args[:kind] || args['kind'])&.dup
      @series_kind = args[:series_kind] || args['series_kind']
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

      return push_bin_counts(value) if key == 'bin_counts'
      return push_annotation_text(value) if key == 'text' && value.is_a?(String)

      case value
      when String
        self.plot_kind = value.dup if key == 'kind'
        if key == 'series_kind' && @series_kind != value
          @series_kind = value.dup
          push_numbers('c', @integer_c) if @integer_c
        end
        GRM.args_push(@args, key, 's', :const_string, value)
      when Integer, Float
        push_number(key, value)
      when TrueClass, FalseClass
        GRM.args_push(@args, key, 'i', :int, value ? 1 : 0)
      when Array
        push_array(key, value)
      when Args, Hash
        child = value.is_a?(Args) ? value : Args.new(**value)
        attach_series([child]) if key == 'series'
        @references << child
        GRM.args_push(@args, key, 'a', :voidp, child.address)
        child.to_gr.free = nil
      else
        raise TypeError, "Unsupported value for key '#{key}': #{value.class}"
      end
    end

    def clear
      GRM.args_clear(@args)
      @kind = nil
      @series_kind = nil
      @series = nil
      @integer_c = nil
      @theta = nil
      @references.clear
    end

    def address
      @args.to_i
    end

    def to_gr
      @args
    end

    protected

    # A series may already contain c when the parent plot supplies its kind.
    def plot_kind=(kind)
      return if @kind == kind

      @kind = kind
      push_numbers('c', @integer_c) if @integer_c
      attach_series(@series) if @series
    end

    private

    def attach_series(series)
      @series = series
      kinds = Array(@kind)
      series.each_with_index { |child, i| child.plot_kind = kinds[i] || kinds.first }
    end

    # GRM selects the integer format for theta by the presence of bin_counts.
    def push_bin_counts(value)
      if value == false || value == 0
        GRM.args_remove(@args, 'bin_counts')
        push_numbers('theta', @theta) if @theta
        return 1
      end

      count = value == true ? 1 : checked_integer('bin_counts', value)
      push_integers('theta', @theta) if @theta
      GRM.args_push(@args, 'bin_counts', 'i', :int, count)
    end

    # Interaction events use integer x/y. Annotations need doubles even
    # when text is added after the coordinates.
    def push_annotation_text(text)
      Fiddle::Pointer.malloc(Fiddle::SIZEOF_INT, Fiddle::RUBY_FREE) do |output|
        %w[x y].each do |key|
          next unless GRM.args_values(@args, key, 'i', :voidp, output) == 1

          GRM.args_push(@args, key, 'd', :double, output[0, output.size].unpack1('i').to_f)
        end
      end
      GRM.args_push(@args, 'text', 's', :const_string, text)
    end

    def push_number(key, value)
      @integer_c = nil if key == 'c'
      @theta = nil if key == 'theta'
      if DOUBLE_KEYS.include?(key) || (%w[x y].include?(key) && GRM.args_contains(@args, 'text') == 1)
        return GRM.args_push(@args, key, 'd', :double, value.to_f)
      end

      if value.is_a?(Integer) || INTEGER_KEYS.include?(key) || COLOR_KEYS.include?(key)
        GRM.args_push(@args, key, 'i', :int, checked_integer(key, value))
      else
        GRM.args_push(@args, key, 'd', :double, value)
      end
    end

    def checked_integer(key, value)
      unless value.is_a?(Integer) || (value.is_a?(Float) && value.finite? && value == value.to_i)
        raise ArgumentError, "Expected an integer for key '#{key}'"
      end
      raise RangeError, "Integer out of range for key '#{key}'" unless INT_RANGE.cover?(value)

      value.to_i
    end

    def push_array(key, values)
      raise ArgumentError, "Array value for key '#{key}' cannot be empty" if values.empty?

      case values.first
      when Array
        push_matrix(key, values)
      when Integer, Float
        validate_numbers(key, values)
        result = push_numbers(key, values)
        # A later kind or bin_counts can change the element type.
        case key
        when 'c'
          @integer_c = values.all?(Integer) ? values.dup : nil
        when 'theta'
          @theta = values.dup
        end
        result
      when String
        raise ArgumentError, "Expected strings for key '#{key}'" unless values.all?(String)
        raise ArgumentError, "Expected an RGB triplet for key '#{key}'" if COLOR_KEYS.include?(key)

        self.plot_kind = values.dup if key == 'kind'
        @references.concat(values)
        push_buffer(key, 'nS', values.size, values.map { |v| Fiddle::Pointer[v].to_i }.pack('J*'))
      when Args, Hash
        unless values.all? { |v| v.is_a?(Args) || v.is_a?(Hash) }
          raise ArgumentError, "Expected argument containers for key '#{key}'"
        end

        children = values.map { |v| v.is_a?(Args) ? v : Args.new(**v) }
        attach_series(children) if key == 'series'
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

      if %w[absolute relative].include?(key)
        # Error bars take separate arrays for downward and upward errors.
        raise ArgumentError, "Expected two arrays for key '#{key}'" unless rows.size == 2 && cols.positive?

        rows.each { |row| validate_numbers(key, row) }
        down, up = rows.map { |row| row.pack('d*') }
        @references.push(down, up)
        return GRM.args_push(@args, key, 'nDnD', :int, cols, :voidp, down, :int, cols, :voidp, up)
      end

      push(key, rows.flatten(1))
      push("#{key}_dims", [cols, rows.size])
    end

    def validate_numbers(key, values)
      return if values.all? { |v| v.is_a?(Integer) || v.is_a?(Float) }

      raise ArgumentError, "Expected numeric values for key '#{key}'"
    end

    def push_numbers(key, values)
      if COLOR_KEYS.include?(key) && values.size != 3
        raise ArgumentError, "Expected an RGB triplet for key '#{key}'"
      end

      if double_array?(key, values)
        push_buffer(key, 'nD', values.size, values.pack('d*'))
      else
        push_integers(key, values)
      end
    end

    def double_array?(key, values)
      return GRM.args_contains(@args, 'bin_counts') == 0 if key == 'theta'
      return false if INTEGER_ARRAY_KEYS.include?(key)
      return true if DOUBLE_ARRAY_KEYS.include?(key) || DOUBLE_KEYS.include?(key) || COLOR_KEYS.include?(key)

      # Bar and pie charts also accept integer color indices in c.
      if key == 'c'
        kind = @series_kind || Array(@kind).first
        return true if %w[imshow isosurface volume scatter scatter3].include?(kind)
      end

      !values.all?(Integer)
    end

    def push_integers(key, values)
      integers = values.map { |v| checked_integer(key, v) }
      push_buffer(key, 'nI', integers.size, integers.pack('i*'))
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
