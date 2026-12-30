#!/usr/bin/env ruby
# frozen_string_literal: true

require 'optparse'
require 'colorize'
require 'tempfile'

skip_list = []
interval = 0.5
color = true
output_stderr = false
start_at = 0

opt_parser = OptionParser.new do |opts|
  opts.banner = "autorun.rb (Run examples automatically)\nUsage: #{__FILE__} [options]\nRun gtk.rb separately."

  opts.on('-h', '--help', 'Show this message') do
    puts opts
    exit
  end

  opts.on('-s', '--skip FNAMES', Array, 'Skip examples') do |skip|
    skip_list = skip
  end

  opts.on('--interval SEC', Float, 'Interval between examples [0.5]') do |sec|
    interval = sec
  end

  opts.on('--[no-]color', 'Colorize output') do |v|
    color = v
  end

  opts.on('-e', '--output-error', 'Show output from examples') do |v|
    output_stderr = v
  end

  opts.on('--start-at N', Integer, 'Start at Nth example (0 based)') do |n|
    start_at = n
  end
end

opt_parser.parse!
abort '--start-at must be nonnegative' if start_at.negative?
abort '--interval must be nonnegative' if interval.negative?

Dir.chdir(__dir__)

# The GTK example exits when its window is closed manually.
examples_list = Dir.glob('*.rb') - [File.basename(__FILE__), 'gtk.rb'] - skip_list
total = examples_list.size
failed = false

examples_list.drop(start_at).each_with_index do |example, idx|
  print "(#{start_at + idx + 1}/#{total})\t#{example}".ljust(30)
  start_time = Time.now
  args = example == 'xyz.rb' ? ['assets/dna.xyz'] : []

  Tempfile.create('gr-example') do |output|
    success = IO.pipe do |reader, writer|
      child = Process.detach(Process.spawn(RbConfig.ruby, example, *args, in: reader, out: output, err: output))
      reader.close
      writer.sync = true

      begin
        child.join(2)
        writer.puts until child.join(1)
      rescue Errno::EPIPE
        # The example closed stdin while it was exiting.
      end
      child.value.success?
    end

    failed ||= !success
    status = success ? '[success]' : '[failure]'
    status = success ? status.green : status.red if color
    puts "\t#{(Time.now - start_time).round}s\t#{status}"

    if output_stderr
      output.rewind
      output.each_line { |line| print(color ? line.yellow : line) }
    end
  end

  sleep(interval)
end

exit(failed ? 1 : 0)
