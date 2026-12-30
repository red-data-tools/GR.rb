# frozen_string_literal: true

module GRM
  # Converts Ruby values to the types used by a native grm_args_t.
  class Args
    # Numeric formats come from key_to_formats and the readers in GRM's plot.cxx.
    # A key may use different formats for a scalar and an array.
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
      raise Error, 'Could not allocate GRM arguments' if @args.null?

      @args.free = FFI['grm_args_delete']
      @children = {}
      @numeric_inputs = {}
      @inherited_bin_counts = false
      push_initial_values(args)
    end

    def push(key, value)
      to_gr
      key = key.to_s if key.is_a?(Symbol)
      raise TypeError, 'Expected a String or Symbol key' unless key.is_a?(String)
      raise ArgumentError, 'GRM argument keys cannot contain NUL bytes' if key.include?("\0")

      if defined?(Numo::NArray) && value.is_a?(Numo::NArray)
        raise ArgumentError, "Numo::NArray with dimension > 2 is not supported for key '#{key}'" unless (1..2).cover?(value.ndim)

        value = value.to_a
      end

      return push_bin_counts(value) if key == 'bin_counts'

      case value
      when String
        push_string(key, value)
      when Integer, Float
        push_number(key, value)
      when TrueClass, FalseClass
        store(key, 'i', :int, value ? 1 : 0)
      when Array
        push_array(key, value)
      when Args, Hash
        push_args(key, value)
      else
        raise TypeError, "Unsupported value for key '#{key}': #{value.class}"
      end
    end

    def clear
      GRM.args_clear(to_gr)
      @children.each_value { |children| children.each { |child| child.invalidate } }
      @children.clear
      @kind = nil
      @series_kind = nil
      @numeric_inputs.clear
      nil
    end

    def address
      to_gr.to_i
    end

    def to_gr
      @args || raise(Error, 'GRM arguments were released by their parent')
    end

    protected

    attr_accessor :parent

    def push_initial_values(args, inherited_kind: nil)
      # Resolve the series format before packing c, regardless of keyword order.
      @kind = (args[:kind] || args['kind'] || inherited_kind)&.dup
      @series_kind = (args[:series_kind] || args['series_kind'])&.dup
      args.each { |key, value| push(key, value) }
    end

    def validate_bin_counts
      @numeric_inputs['theta']&.each { |value| checked_integer('theta', value) }
    end

    def inherit_bin_counts(enabled)
      return 1 if @inherited_bin_counts == enabled

      theta = @numeric_inputs['theta']
      as_double = !enabled && GRM.args_contains(@args, 'bin_counts') == 0
      return 0 if theta && write_numeric_array('theta', theta, as_double: as_double) != 1

      @inherited_bin_counts = enabled
      1
    end

    def invalidate
      @children.each_value { |children| children.each { |child| child.invalidate } }
      @children.clear
      @numeric_inputs.clear
      @args = nil
      @parent = nil
    end

    # A series may already contain c when the parent plot supplies its kind.
    def plot_kind=(kind)
      return if @kind == kind

      @kind = kind
      colors = @numeric_inputs['c']
      write_numeric_array('c', colors) if colors
      apply_series_kinds(@children.fetch('series', []))
    end

    private

    def initialize_copy(_other)
      raise TypeError, 'GRM::Args cannot be copied'
    end

    def push_string(key, value)
      case key
      when 'text'
        return push_annotation_text(value)
      when 'kind'
        self.plot_kind = value.dup
      when 'series_kind'
        if @series_kind != value
          @series_kind = value.dup
          colors = @numeric_inputs['c']
          write_numeric_array('c', colors) if colors
        end
      end

      store(key, 's', :const_string, value)
    end

    def apply_series_kinds(series)
      kinds = Array(@kind)
      series.each_with_index do |child, index|
        child.plot_kind = kinds[index] || kinds.first
      end
    end

    def push_args(key, value)
      child = build_child(key, value, 0)
      return 0 unless prepare_children(key, [child])

      store(key, 'a', :voidp, child.address, children: [child])
    end

    def push_args_array(key, values)
      unless values.all? { |value| value.is_a?(Args) || value.is_a?(Hash) }
        raise ArgumentError, "Expected argument containers for key '#{key}'"
      end

      children = values.map.with_index { |value, index| build_child(key, value, index) }
      return 0 unless prepare_children(key, children)

      packed = children.map(&:address).pack('J*')
      store(key, 'nA', :int, children.size, :voidp, packed, children: children)
    end

    def build_child(key, value, index)
      return value if value.is_a?(Args)
      return Args.new(**value) unless key == 'series'

      kinds = Array(@kind)
      Args.new.tap do |child|
        child.push_initial_values(value, inherited_kind: kinds[index] || kinds.first)
      end
    end

    def prepare_children(key, children)
      if children.uniq.size != children.size
        raise ArgumentError, 'A GRM argument container cannot appear twice in an array'
      end

      children.each do |child|
        child.to_gr
        raise ArgumentError, 'GRM arguments already belong to a parent' if child.parent
      end

      ancestor = self
      while ancestor
        raise ArgumentError, 'GRM argument containers cannot contain cycles' if children.include?(ancestor)

        ancestor = ancestor.parent
      end
      return true unless key == 'series'

      bin_counts = bin_counts_enabled?
      children.each { |child| child.validate_bin_counts } if bin_counts
      apply_series_kinds(children)
      children.all? { |child| child.inherit_bin_counts(bin_counts) == 1 }
    end

    # GRM selects the integer format for theta by the presence of bin_counts.
    def push_bin_counts(value)
      count = checked_integer('bin_counts', value == true ? 1 : value) unless [false, 0].include?(value)
      series = @children.fetch('series', [])
      enabled = !count.nil? || @inherited_bin_counts
      series.each { |child| child.validate_bin_counts } if enabled
      theta = @numeric_inputs['theta']
      return 0 if theta && write_numeric_array('theta', theta, as_double: !enabled) != 1
      return 0 unless series.all? { |child| child.inherit_bin_counts(enabled) == 1 }

      if count
        store('bin_counts', 'i', :int, count)
      else
        GRM.args_remove(@args, 'bin_counts')
        release_children('bin_counts')
        1
      end
    end

    def bin_counts_enabled?
      @inherited_bin_counts || GRM.args_contains(@args, 'bin_counts') == 1
    end

    # Interaction events use integer x/y. Annotations need doubles even
    # when text is added after the coordinates.
    def push_annotation_text(text)
      Fiddle::Pointer.malloc(Fiddle::SIZEOF_INT, Fiddle::RUBY_FREE) do |output|
        %w[x y].each do |key|
          next unless GRM.args_values(@args, key, 'i', :voidp, output) == 1

          store(key, 'd', :double, output[0, output.size].unpack1('i').to_f)
        end
      end
      store('text', 's', :const_string, text)
    end

    def push_number(key, value)
      if DOUBLE_KEYS.include?(key) || (%w[x y].include?(key) && GRM.args_contains(@args, 'text') == 1)
        return store(key, 'd', :double, value.to_f)
      end

      if value.is_a?(Integer) || INTEGER_KEYS.include?(key) || COLOR_KEYS.include?(key)
        store(key, 'i', :int, checked_integer(key, value))
      else
        store(key, 'd', :double, value)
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
        push_numeric_array(key, values)
      when String
        push_string_array(key, values)
      when Args, Hash
        push_args_array(key, values)
      else
        raise ArgumentError, "Unsupported array elements for key '#{key}'"
      end
    end

    def push_numeric_array(key, values)
      validate_numbers(key, values)
      write_numeric_array(key, values)
    end

    def push_string_array(key, values)
      raise ArgumentError, "Expected strings for key '#{key}'" unless values.all?(String)
      raise ArgumentError, "Expected an RGB triplet for key '#{key}'" if COLOR_KEYS.include?(key)

      self.plot_kind = values.dup if key == 'kind'
      push_buffer(key, 'nS', values.size, values.pack('p*'))
    end

    def push_matrix(key, rows)
      cols = rows.first.size
      unless rows.all? { |row| row.is_a?(Array) && row.size == cols }
        raise ArgumentError, "All rows in 2D array for key '#{key}' must have the same length"
      end

      return push_error_bar_arrays(key, rows, cols) if %w[absolute error relative].include?(key)

      push(key, rows.flatten(1))
      push("#{key}_dims", [cols, rows.size])
    end

    # GRM takes separate arrays for downward and upward errors.
    def push_error_bar_arrays(key, rows, cols)
      raise ArgumentError, "Expected two arrays for key '#{key}'" unless rows.size == 2 && cols.positive?

      rows.each { |row| validate_numbers(key, row) }
      down, up = rows.map { |row| row.pack('d*') }
      store(key, 'nDnD', :int, cols, :voidp, down, :int, cols, :voidp, up)
    end

    def validate_numbers(key, values)
      return if values.all? { |v| v.is_a?(Integer) || v.is_a?(Float) }

      raise ArgumentError, "Expected numeric values for key '#{key}'"
    end

    def write_numeric_array(key, values, as_double: double_array?(key, values))
      raise ArgumentError, "Expected an RGB triplet for key '#{key}'" if COLOR_KEYS.include?(key) && values.size != 3

      result = if as_double
                 push_buffer(key, 'nD', values.size, values.pack('d*'))
               else
                 push_integers(key, values)
               end
      # These arrays may need a different format when kind or bin_counts changes.
      if result == 1 && (key == 'theta' || (key == 'c' && values.all?(Integer)))
        @numeric_inputs[key] = values.dup
      end
      result
    end

    def double_array?(key, values)
      return !bin_counts_enabled? if key == 'theta'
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
      # GRM copies numeric arrays and strings during the call.
      store(key, format, :int, count, :voidp, packed)
    end

    def store(key, format, *values, children: [])
      result = GRM.args_push(@args, key, format, *values)
      return result unless result == 1

      @numeric_inputs.delete(key)
      release_children(key)
      unless children.empty?
        # GRM frees these containers when the argument is replaced or cleared.
        children.each do |child|
          child.to_gr.free = nil
          child.parent = self
        end
        @children[key.dup.freeze] = children
      end
      result
    end

    def release_children(key)
      @children.delete(key)&.each { |child| child.invalidate }
    end
  end
end
