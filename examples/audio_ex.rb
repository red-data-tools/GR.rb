# frozen_string_literal: true

# https://github.com/sciapp/python-gr/blob/master/examples/audio_ex.py

require 'wavefile'
require 'gr'

SAMPLES = 2048
assets_dir = File.expand_path('assets', __dir__)
file_path = File.join(assets_dir, 'Monty_Python.wav')

wave = WaveFile::Reader.new(file_path)

GR.setwindow(0, SAMPLES, -30_000, 30_000)
GR.setviewport(0.05, 0.95, 0.05, 0.95)
GR.setlinecolorind(218)
GR.setfillintstyle(1)
GR.setfillcolorind(208)

pid = case RbConfig::CONFIG['host_os']
      when /mswin|msys|mingw|cygwin|bccwin|wince|emc/ # Windows
        command = <<~'POWERSHELL'
          $ErrorActionPreference = 'Stop'
          $player = New-Object System.Media.SoundPlayer $env:GR_EXAMPLE_WAV
          $player.Load()
          Write-Output 'Loaded'
          $player.PlaySync()
        POWERSHELL
        IO.pipe do |reader, writer|
          player = spawn({ 'GR_EXAMPLE_WAV' => file_path }, 'powershell', '-NoProfile', '-Command', command, out: writer)
          writer.close
          abort 'Could not load the WAV file.' unless reader.gets&.strip == 'Loaded'
          player
        end
      when /darwin|mac os/ # Mac
        spawn('afplay', file_path)
      when /linux/ # Linux
        spawn('aplay', file_path)
      else
        abort 'This example supports Windows, macOS, and Linux audio playback.'
      end
Process.detach(pid)

frames_played = 0
sample_rate = wave.format.sample_rate.to_f
start_time = Process.clock_gettime(Process::CLOCK_MONOTONIC)
wave.each_buffer(SAMPLES) do |buffer|
  amplitudes = buffer.samples
  # TODO: power
  GR.clearws
  GR.fillrect(0, SAMPLES, -30_000, 30_000)
  GR.grid(40, 1200, 0, 0, 5, 5)
  GR.polyline((1..amplitudes.size).to_a, amplitudes)
  GR.updatews
  frames_played += amplitudes.size
  waiting_time = frames_played / sample_rate - (Process.clock_gettime(Process::CLOCK_MONOTONIC) - start_time)
  sleep(waiting_time) if waiting_time.positive?
end
