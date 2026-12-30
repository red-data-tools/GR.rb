# frozen_string_literal: true

# This sample uses druby and parallel to enable multiprocessing.
# * dRuby is a distributed object system for Ruby.
# * Parallel run ruby code in parallel Processes.

require 'optparse'
require 'numo/narray'
require 'drb/drb'
require 'parallel'
require 'etc'

def number_of_cores_in_cpu
  abort 'This example requires fork.' unless Process.respond_to?(:fork)

  cores = Etc.nprocessors
  cores > 4 ? cores - 1 : cores
end

opt = {
  processes: number_of_cores_in_cpu,
  epochs: 100,
  port: 12_344
}

OptionParser.new do |op|
  op.on('-p n', '--processes', Integer) { |v| opt[:processes] = v }
  op.on('-e n', '--epochs', Integer) { |v| opt[:epochs] = v }
  op.on('-P n', '--port', Integer) { |v| opt[:port] = v }
  op.parse!(ARGV)
end

def mandel(c, iters)
  output = Numo::UInt32.zeros(c.shape)
  z = Numo::DComplex.zeros(c.shape)
  iters.times do |i|
    notdone = (z.real * z.real + z.imag * z.imag < 4.0)
    output[notdone] = i
    z[notdone] = z[notdone]**2 + c[notdone]
  end
  output[output.eq(iters - 1)] = 0
  Numo::UInt8.cast(output * 255 / (iters - 1))
end

def create_fractal(min_x, max_x, min_y, max_y, image, iters)
  height = image.shape[0]
  width = image.shape[1]

  r1 = Numo::DFloat.linspace(min_x, max_x, width)
  r2 = Numo::DFloat.linspace(min_y, max_y, height)
  c = r1 + r2.expand_dims(1) * Complex('1.0i')
  mandel(c, iters).transpose
end

x = -0.9223327810370947027656057193752719757635
y = 0.3102598350874576432708737495917724836010

fs = Array.new(opt[:epochs]) do |i|
  0.5 * (0.9**i)
end

druby_server = nil
gr_client = nil
uri = "druby://localhost:#{opt[:port]}"

begin
  IO.pipe do |reader, writer|
    druby_server = fork do
      reader.close
      DRb.start_service(uri, Array.new(opt[:epochs]))
      writer.puts 'ready'
      writer.close
      DRb.thread.join
    end
    writer.close
    abort 'Could not start the DRb server.' unless reader.gets
  end

  gr_client = fork do
    require 'gr'
    q = DRbObject.new_with_uri(uri)
    opt[:epochs].times do |i|
      while (ca = q.at(i)).nil?
        sleep 0.2
      end
      ca += 1000.0
      GR.clearws
      GR.setviewport(0, 1, 0, 1)
      GR.setcolormap(13)
      GR.cellarray(0, 1, 0, 1, 500, 500, ca)
      GR.updatews
      q[i] = nil
      sleep 0.5
    end
  end

  Parallel.each_with_index(fs, in_processes: opt[:processes]) do |f, i|
    image = Numo::UInt8.zeros(500, 500)
    pixels = create_fractal(x - f, x + f, y - f, y + f, image, 400)
    q = DRbObject.new_with_uri(uri)
    q[i] = pixels
  end

  _, status = Process.wait2(gr_client)
  gr_client = nil
  abort 'The GR client failed.' unless status.success?
ensure
  [gr_client, druby_server].compact.each do |pid|
    Process.kill(:TERM, pid)
  rescue Errno::ESRCH
    # The child has already exited.
  ensure
    Process.wait(pid)
  end
end
