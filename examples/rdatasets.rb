# frozen_string_literal: true

# Rdatasets (0.8 or later)
# https://github.com/kojix2/rdatasets

require 'rdatasets'
require 'gr/plot'

passenger = Rdatasets.load('datasets', 'AirPassengers')
time = passenger['time'].to_a
value = passenger['value'].to_a

opts = { title: 'Monthly air passenger numbers, 1949–1960',
         ylabel: "Passenger numbers (1000's)",
         xlabel: 'Date' }
GR.plot(time, value, opts)
sleep 1.5
GR.step(time, value, opts)
sleep 1.5
GR.stem(time, value, opts)
sleep 1.5
year_labels = time.map { |date| date == date.to_i ? date.to_i.to_s : '' }
GR.barplot(year_labels, value, opts)
sleep 1.5

volcano = Rdatasets.load('datasets', 'volcano').drop('rownames').rows

opts = { title: "Auckland's Maunga Whau Volcano" }
GR.contour(volcano, opts)
sleep 1.5
GR.tricont(volcano, opts)
sleep 1.5
GR.contourf(volcano, opts)
sleep 1.5
GR.heatmap(volcano, opts)
sleep 1.5
GR.surface(volcano, opts)
sleep 1.5
GR.trisurf(volcano, opts)
sleep 1.5
GR.wireframe(volcano, opts)
sleep 1.5
