# GR.rb

[![Gem Version](https://img.shields.io/gem/v/ruby-gr?color=brightgreen)](https://rubygems.org/gems/ruby-gr)
[![CI](https://github.com/red-data-tools/GR.rb/workflows/CI/badge.svg)](https://github.com/red-data-tools/GR.rb/actions)
[![Docs Latest](https://img.shields.io/badge/docs-latest-blue.svg)](https://red-data-tools.github.io/GR.rb/)
[![Lines of Code](https://img.shields.io/endpoint?url=https%3A%2F%2Ftokei.kojix2.net%2Fbadge%2Fgithub%2Fred-data-tools%2FGR.rb%2Flines)](https://tokei.kojix2.net/github/red-data-tools/GR.rb)

[![rdatasets-1](https://i.imgur.com/XEQ6wKs.png)](https://github.com/red-data-tools/GR.rb/blob/main/examples/rdatasets.rb)
[![stem](https://i.imgur.com/3w0Ejrm.png)](https://github.com/red-data-tools/GR.rb/blob/main/examples/fast_plots.rb)
[![histogram](https://i.imgur.com/xUdoA2s.png)](https://github.com/red-data-tools/GR.rb/blob/main/examples/fast_plots.rb)
[![barplot](https://i.imgur.com/52bOFKE.png)](https://github.com/red-data-tools/GR.rb/blob/main/examples/fast_plots.rb)
[![scatter3](https://i.imgur.com/yTTVetQ.png)](https://github.com/red-data-tools/GR.rb/blob/main/examples/fast_plots.rb)
[![volume](https://i.imgur.com/CuRN6oC.png)](https://github.com/red-data-tools/GR.rb/blob/main/examples/fast_plots.rb)
[![griddata](https://i.imgur.com/58HdYDo.png)](https://github.com/red-data-tools/GR.rb/blob/main/examples/griddata.rb)
[![2darray](https://i.imgur.com/aKR2FJG.png)](https://github.com/red-data-tools/GR.rb/blob/main/examples/2darray.rb)
[![2dpolararray](https://i.imgur.com/cmSrxvS.png)](https://github.com/red-data-tools/GR.rb/blob/main/examples/2dpolararray.rb)
[![hexbin](https://i.imgur.com/unWhQHr.png)](https://github.com/red-data-tools/GR.rb/blob/main/examples/hexbin.rb)
[![rdatasets-2](https://i.imgur.com/ZPit2F5.png)](https://github.com/red-data-tools/GR.rb/blob/main/examples/rdatasets.rb)
[![rdatasets-3](https://i.imgur.com/TbNoxwy.png)](https://github.com/red-data-tools/GR.rb/blob/main/examples/rdatasets.rb)
[![surface](https://i.imgur.com/sWdaHme.png)](https://github.com/red-data-tools/GR.rb/blob/main/examples/kws2.rb)
[![face](https://i.imgur.com/uLCKi2r.png)](https://github.com/red-data-tools/GR.rb/blob/main/examples/face.rb)
[![shade](https://i.imgur.com/VJmS3EQ.png)](https://github.com/red-data-tools/GR.rb/blob/main/examples/shade_ex.rb)

:bar_chart: [GR framework](https://github.com/sciapp/gr) - powerful visualization library - for Ruby

## Installation

First, [install GR](#gr-installation). If your goal is to draw plots from Ruby,
install [`gr-plot`](https://github.com/red-data-tools/gr-plot).

```sh
gem install gr-plot
```

For low-level access to the GR, GR3, and GRM native libraries, install the
`ruby-gr` gem directly.

```sh
gem install ruby-gr
```

Starting with `ruby-gr` 0.73.30.0, GR, GR3, and GRM accept Ruby arrays without
installing Numo. To pass Numo arrays, install either `numo-narray` or
`numo-narray-alt` and load it with `require 'numo/narray'`. Both gems expose
the same namespace, so select one per application.

If [pkg-config](https://github.com/ruby-gnome/pkg-config) cannot find the GR
shared libraries, set `GRDIR` to the root of your GR installation.

```sh
export GRDIR="/your/path/to/gr"
```

## Quick Start

:point_right: [Plotting examples on the wiki](https://github.com/red-data-tools/GR.rb/wiki/Plotting-functions)

<p align="center">
  <img src="https://user-images.githubusercontent.com/5798442/69689128-74cb1480-110b-11ea-9097-29e878a19e8f.png">
</p>

```ruby
require 'gr/plot'

x = [0, 0.2, 0.4, 0.6, 0.8, 1.0]
y = [0.3, 0.5, 0.4, 0.2, 0.6, 0.7]

# show the figure
GR.plot(x, y)

# Save the figure in PNG format.
GR.savefig("figure.png")
```

GR.rb supports [Jupyter Notebook and JupyterLab](https://github.com/red-data-tools/GR.rb/wiki/Jupyter-Notebook).

## API Overview

#### [GR::Plot - A simple, matlab-style API](https://github.com/red-data-tools/gr-plot)

```ruby
require 'gr/plot'
GR.plot([0, 1, 2], [0, 1, 4])
```

List of available functions.

[`plot`](https://github.com/red-data-tools/GR.rb/wiki/Plotting-functions#plot)
[`step`](https://github.com/red-data-tools/GR.rb/wiki/Plotting-functions#step)
[`plot3`](https://github.com/red-data-tools/GR.rb/wiki/Plotting-functions#plot3)
[`polar`](https://github.com/red-data-tools/GR.rb/wiki/Plotting-functions#polar)
[`scatter`](https://github.com/red-data-tools/GR.rb/wiki/Plotting-functions#scatter)
[`scatter3`](https://github.com/red-data-tools/GR.rb/wiki/Plotting-functions#scatter3)
[`stem`](https://github.com/red-data-tools/GR.rb/wiki/Plotting-functions#stem)
[`barplot`](https://github.com/red-data-tools/GR.rb/wiki/Plotting-functions#barplot)
[`histogram`](https://github.com/red-data-tools/GR.rb/wiki/Plotting-functions#histogram)
[`polarhistogram`](https://github.com/red-data-tools/GR.rb/wiki/Plotting-functions#polarhistogram)
[`hexbin`](https://github.com/red-data-tools/GR.rb/wiki/Plotting-functions#hexbin)
[`contour`](https://github.com/red-data-tools/GR.rb/wiki/Plotting-functions#contour)
[`contourf`](https://github.com/red-data-tools/GR.rb/wiki/Plotting-functions#contourf)
[`tricont`](https://github.com/red-data-tools/GR.rb/wiki/Plotting-functions#tricont)
[`surface`](https://github.com/red-data-tools/GR.rb/wiki/Plotting-functions#surface)
[`trisurf`](https://github.com/red-data-tools/GR.rb/wiki/Plotting-functions#trisurf)
[`wireframe`](https://github.com/red-data-tools/GR.rb/wiki/Plotting-functions#wireframe)
[`volume`](https://github.com/red-data-tools/GR.rb/wiki/Plotting-functions#volume)
[`heatmap`](https://github.com/red-data-tools/GR.rb/wiki/Plotting-functions#heatmap)
[`polarheatmap`](https://github.com/red-data-tools/GR.rb/wiki/Plotting-functions#polarheatmap)
[`shade`](https://github.com/red-data-tools/GR.rb/wiki/Plotting-functions#shade)
[`imshow`](https://github.com/red-data-tools/GR.rb/wiki/Plotting-functions#imshow)
[`isosurface`](https://github.com/red-data-tools/GR.rb/wiki/Plotting-functions#isosurface)

See [GR.rb Wiki](https://github.com/red-data-tools/GR.rb/wiki) for details.
Some GR module methods are overwritten. Code has been moved to [gr-plot](https://github.com/red-data-tools/gr-plot).

#### GR - A module for calling native GR functions

2-D Plots and common 3-D Plots.

```ruby
require 'gr'

# For example
GR.setviewport(0.1, 0.9, 0.1, 0.9)
GR.setwindow(0.0, 20.0, 0.0, 20.0)
```

#### GR3 - A module for calling native GR3 functions

Complex 3D scenes.

```ruby
require 'gr3'

# For example
GR3.cameralookat(-3, 2, -2, 0, 0, 0, 0, 0, -1)
```

### Using GR.rb non-interactively

GR uses a [GKS workstation](https://gr-framework.org/workstations.html) to
display plots. For scripts and CI, set `GKS_WSTYPE=100` before loading GR to
suppress display output. You can still export explicitly with `GR.savefig`
or `GR.beginprint`.

```sh
export GKS_WSTYPE=100
```

### Running the examples from source

With GR installed and the GR.rb and gr-plot repositories checked out side
by side, run this from the GR.rb directory.

```sh
bundle install
GKS_WSTYPE=100 bundle exec ruby -Ilib -I../gr-plot/lib examples/getting_started.rb </dev/null
```

The starting example works with ordinary Ruby arrays. Other examples may
require additional gems named in their `require` statements. See
[save_figures.rb](https://github.com/red-data-tools/GR.rb/blob/main/examples/save_figures.rb)
and [save_videos.rb](https://github.com/red-data-tools/GR.rb/blob/main/examples/save_videos.rb)
for file output.

## Documentation

- [GR.rb Wiki](https://github.com/red-data-tools/GR.rb/wiki)
- [GR.rb API reference](https://red-data-tools.github.io/GR.rb/)
- [gr-plot API reference](https://red-data-tools.github.io/gr-plot/GR.html)
- [GR Framework](https://gr-framework.org/) - The official GR reference.

## GR Installation

### Installing an official release (recommended)

Download the [latest release](https://github.com/sciapp/gr/releases) and place it where you want. Then set environment variable `GRDIR`.

```sh
export GRDIR="your/path/to/gr"
```

macOS : See ["How to open apps from un-notarized or unidentified developers"](https://support.apple.com/en-us/HT202491) in the Apple documentation.

### Using package managers

The third party GR packages for Mac, Linux and Windows are available for advanced users. However, these packages are provided by OSS volunteers and may not be the latest version or support some features (such as video output). If you find any problem, please report the issue [here](https://github.com/red-data-tools/GR.rb/issues).

#### Mac - Homebrew

```sh
brew install libgr
export GKS_WSTYPE=411 # Set the workstation type to gksqt (recommended)
```

#### Linux - openSUSE Build service

GR releases are also available from the [openSUSE Build service](https://software.opensuse.org//download.html?project=science%3Agr-framework&package=gr) for CentOS, Debian, Fedora openSUSE and Ubuntu. Obtain a packaged release [here](https://software.opensuse.org//download.html?project=science%3Agr-framework&package=gr).

GR will be installed in `/usr/gr`. Set one of the following environment variables so that GR.rb can find the library.

```sh
export GRDIR="/usr/gr" # Check the location with `dpkg -L gr`
```

```sh
export PKG_CONFIG_PATH="$PKG_CONFIG_PATH:/usr/gr/lib/pkgconfig"
```

#### Windows - MSYS2

If you are using Rubyinstaller, pacman will automatically install [mingw-w64-gr](https://packages.msys2.org/base/mingw-w64-gr) when the gem is installed.

## Contributing

GR.rb is a library under development, so even small improvements like fixing typos are welcome!
Please feel free to send us your PR.

- [Report bugs](https://github.com/red-data-tools/GR.rb/issues)
- Fix bugs and [submit pull requests](https://github.com/red-data-tools/GR.rb/pulls)
- Write, clarify, or fix documentation
- Suggest or add new features
- Update GR packages ( Homebrew, MinGW, red-data-tools )
- Create visualization tools based on GR.rb

If you are not familiar with Ruby gem development, please see
[I'm new to Ruby](https://github.com/red-data-tools/GR.rb/wiki/I%27m-new-to-Ruby)

```
Do you need commit rights to my repository?
Do you want to get admin rights and take over the project?
If so, please feel free to contact us.
```

I've seen a lot of OSS abandoned because no one has commit rights to the original repository anymore; the right to request commit rights for GR.rb is always open.

## Acknowledgements

We would like to thank Josef Heinen, the creator of [GR](https://github.com/sciapp/gr) and [GR.jl](https://github.com/jheinen/GR.jl), Florian Rhiem, the creator of [python-gr](https://github.com/sciapp/python-gr), and all [GR](https://github.com/sciapp/gr) developers.
