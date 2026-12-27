# frozen_string_literal: true

module GRCommons
  # This module provides a way to add FFI methods to the GRBase and GR3Base modules.
  module DefineMethods
    private

    # array_types maps native method names to array conversions by argument index.
    def define_ffi_methods(ffi_module, prefix: '', default_type: :double, array_types: {})
      ffi_module.ffi_methods.each do |method|
        method_name = method.to_s.delete_prefix(prefix)
        conversions = array_types.fetch(method.to_sym, {})

        define_method(method_name) do |*args|
          converted = args.map.with_index do |arg, index|
            if arg.is_a?(Array) || GRCommonUtils.narray?(arg)
              GRCommonUtils.public_send(conversions.fetch(index, default_type), arg)
            elsif arg.respond_to?(:to_gr)
              arg.to_gr
            else
              arg
            end
          end
          ffi_module.public_send(method, *converted)
        end
      end
    end
  end
end
