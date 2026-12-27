# frozen_string_literal: true

require_relative '../test_helper'
require_relative '../../lib/gr_commons/gr_commons'
require 'numo/narray'

class GRCommonsDefineMethodsTest < Test::Unit::TestCase
  def test_array_types_are_selected_by_argument_index
    ffi = Module.new do
      def self.ffi_methods
        %w[gr_sample]
      end

      def self.gr_sample(*args)
        args
      end
    end
    wrapper = Module.new do
      extend GRCommons::DefineMethods
      define_ffi_methods(ffi, prefix: 'gr_', default_type: :float, array_types: { gr_sample: { 1 => :int } })
    end
    sample = Object.new.extend(wrapper)
    packed = [9].pack('i*')
    pointer = Object.new
    pointer.define_singleton_method(:to_gr) { packed }

    floats, integers, raw = sample.sample([0.5, 1], Numo::Int32[2, 3], pointer)
    assert_equal [0.5, 1.0], floats.unpack('f*')
    assert_equal [2, 3], integers.unpack('i*')
    assert_same packed, raw
    assert_same packed, sample.sample([], packed).last
  end
end
