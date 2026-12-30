# frozen_string_literal: true

ENV['GKS_WSTYPE'] ||= '100'

require 'bundler/setup'
Bundler.require(:test)

require 'test/unit'
