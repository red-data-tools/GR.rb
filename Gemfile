# frozen_string_literal: true

source 'https://rubygems.org'

# GRM needs the latest fiddle for C variadic functions.
# gem 'fiddle', git: 'git://github.com/ruby/fiddle.git'
gemspec

group :test do
  gem ENV.fetch('NUMO_NARRAY_GEM', 'numo-narray-alt'), require: 'numo/narray'
  gem 'rake'
  gem 'test-unit'
end

# For maintainace scripts
group :development do
  gem 'colorize'
  gem 'diffy'
  gem 'gr-plot'
end
