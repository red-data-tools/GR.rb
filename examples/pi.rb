# frozen_string_literal: true

require 'gr/plot'
require 'numo/narray'

x = Numo::DFloat.linspace(0, Math::PI, 315)
w = x * Numo::NMath.exp(-2 * x * 1i)

GR.plot(w.real, w.imag, nil, x.to_a, linewidth: 10,
                                   title: 'f(x) = xe^{-2xi}, 0 ≤ x ≤ π',
                                   xlabel: 'Re f(x)',
                                   ylabel: 'Im f(x)')

gets
