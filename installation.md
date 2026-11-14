Installation {#chap:installation}
============

In order to install Liquidsoap you should either download compiled binaries for
your environment, or compile it by yourself. The latest is slightly more
involved, although it is a mostly automated process, but it allows to easily
obtain a cutting-edge version and take part of the development process. These
instructions are for the latest released version at the time of the writing, you
are encouraged to consult the online documentation.

Automated building using opam {#sec:opam}
-----------------------------

The recommended method to install Liquidsoap is by using the [package manager
opam](https://opam.ocaml.org/)\index{opam}. This program, which is available on all major
distributions and architectures, makes it easy to build programs written in
OCaml by installing the required dependencies (the libraries the program needs
to be compiled) and managing consistency between various versions (in
particular, it takes care of recompiling all the affected programs when a
library is installed or updated). Any user can install packages with opam, no
need to be root: the files it installs are stored in a subdirectory of the home
directory, named `.opam`. The opam packages for Liquidsoap and associated
libraries are actively maintained.

### Installing opam

The easiest way to install opam is by following the instructions on the [opam
install page](https://opam.ocaml.org/doc/Install.html), or by installing the
`opam` package with the package manager of your distribution, e.g., for
Ubuntu,

```
sudo apt install opam
```

In any case, you should ensure that you have at least version 2.1 of opam:
the version number can be checked by running `opam --version`.

If you are installing opam for the first time, you should initialize the list of
opam packages with

```
opam init
```

You can answer yes to all the questions it asks (if it complains about the
absence of `bwrap`, either install it or add the flag `--disable-sandboxing` to
the above command line). Next, you should install a supported version of the
OCaml compiler. Not all versions are supported; you can run

```
opam info liquidsoap-lang
```

to find out which OCaml versions are compatible. Liquidsoap needs at least OCaml
5.5. Then create a switch for your chosen version:

```
opam switch create <ocaml version>
```

It does take a few minutes, because it compiles OCaml, so get prepared to have a
coffee.

### Installing Liquidsoap

Once this is done, a typical installation of Liquidsoap with most expected
features is done by executing:

```
opam install ffmpeg liquidsoap
```

This installs `liquidsoap` along with the optional `ffmpeg` package, which
provides most of the expected functionalities (encoding, decoding, metadata
support, etc.) out of the box. External dependencies
(system libraries) are handled automatically by opam: it will ask for your permission
to install them or guide you through the process.

Most of Liquidsoap's dependencies are only optionally installed by opam. For
instance, if you want to enable ogg/opus encoding and decoding after you have
already installed Liquidsoap, you should install the `opus` library by
executing:

```
opam install opus
```

Opam will automatically detect that this library can be used by Liquidsoap and
will recompile it, resulting in added support for this format. The list of all
optional dependencies that you may enable in Liquidsoap can be obtained by
typing

```
opam info liquidsoap
```

and is detailed below.

#### Note for macOS users

When using [Homebrew](https://brew.sh/), you may need
to add the following to your shell configuration so that opam can find the
installed libraries:

```
export CPATH=/opt/homebrew/include
export LIBRARY_PATH=/opt/homebrew/lib
```

### Installing the cutting-edge version

The version of Liquidsoap which is packaged in opam is the latest release of the
software. However, you can also install the cutting-edge version of Liquidsoap,
for instance to test upcoming features. Beware that it might not be as stable as
a release, although this is generally the case: our policy enforces that the
developments in progress are performed apart, and integrated into the main
branch only once they have been tested and reviewed.

In order to install this version, you should first download the repository
containing all the code, which is managed using the git\index{git} version control system:

```
git clone https://github.com/savonet/liquidsoap.git
cd liquidsoap
```

This creates a `liquidsoap` directory with the sources of the `main` branch,
where the next version is developed. If you only want to work on the code, the
simplest is to build it directly, without installing it, as explained in [the
section on building from source](#sec:build-from-source).

Most libraries of the Liquidsoap ecosystem, such as the bindings to FFmpeg,
LAME or SRT, are developed in the same repository, in the `src/modules/synced/`
directory, and published separately on opam from there. The code of `main`
often relies on changes to those libraries which are not published yet. In
order to install `main` with opam, for instance to run it on your radio when a
new version is about to be released, you should thus declare to opam the
packages of Liquidsoap and the libraries you use from your checkout, and then
install them:

```
opam pin -ny .
opam pin -ny src/modules/synced/ffmpeg
opam install liquidsoap ffmpeg
```

The `opam pin` command declares packages to opam without installing them yet:
the first command declares the packages Liquidsoap is split in, which have to
be of the same version, and the second one the bindings to FFmpeg. In order to
declare all the libraries of `src/modules/synced/` at once, and then install
Liquidsoap with the ones you want, you can use

```
opam pin -ny .
for dir in src/modules/synced/*/; do opam pin -ny "$dir"; done
opam install liquidsoap ffmpeg lame srt
```

A version which is already released can be installed from source in the same
way. Its code is found in the branches of the form `vX.Y.x-latest`, such as
`v2.5.x-latest` for the 2.5 versions, from which the rolling releases are built.
For those, the libraries published on opam are generally the right ones, so that
declaring the packages of Liquidsoap is enough:

```
git checkout v2.5.x-latest
opam pin -ny .
opam install liquidsoap
```

From time to time you can update your version by downloading the latest code and
then asking opam to rebuild Liquidsoap:

```
git pull
opam upgrade liquidsoap
```

As an alternative to pinning from source, rolling release binaries are available
for upcoming versions, see [the section on versions and releases](#sec:versions)
below.

#### Libraries developed elsewhere

A library which is not in the repository of Liquidsoap, such as the bindings to
POSIX sockets, can be cloned and pinned directly with opam in order to use its
latest version:

```
git clone https://github.com/savonet/ocaml-posix.git
cd ocaml-posix
opam pin add .
```

Opam will automatically detect the dependency and rebuild Liquidsoap.

Using binaries
--------------

If you want to avoid compiling Liquidsoap, or if opam is not working on your
platform, the easiest way is to use precompiled binaries of Liquidsoap, if
available.

Binary packages and docker images are provided in two flavors:

- The main `liquidsoap` packages are compiled with all available features and
  functions. This is a good starting point for general-purpose development.
- Packages and images labelled `-minimal` are compiled without extra libraries
  and with a limited set of essential optional features. These are recommended
  for production if they meet your needs, as they reduce size, memory usage, and
  the chance of issues from unused optional dependencies.

Each binary build comes with a corresponding `*.config` file listing all
features included. You can also inspect a running installation with
`liquidsoap --build-config`.

### Linux

Official packages are available for Debian, Ubuntu, Fedora and Alpine (see the
supported releases table in the [versions section](#sec:versions)). The Debian
and Ubuntu packages ship with their own build of FFmpeg, so no third-party
repository has to be enabled. The Fedora packages use the FFmpeg of Fedora,
which leaves out patent-encumbered codecs such as the H.264 encoder: installing
the full FFmpeg from [RPM Fusion](https://rpmfusion.org/Howto/Multimedia) adds
them, without having to reinstall Liquidsoap.

The simplest way to get them is to add our package repository to your system,
which the following command does for you:

```
curl -fsSL https://repo.liquidsoap.info/setup.sh | sudo sh
```

It asks which release to follow, after which Liquidsoap is installed and
upgraded with the rest of the system, by `apt-get install liquidsoap`,
`dnf install liquidsoap` or `apk add liquidsoap` depending on your distribution.
The packages can also be downloaded by hand from the [Liquidsoap release
page](https://github.com/savonet/liquidsoap/releases).

Your distribution may also carry its own `liquidsoap` package (e.g. via
`sudo apt install liquidsoap`), though these may lag behind the latest release.

### macOS

No pre-built binaries are provided for macOS. The preferred installation method
is opam, as described above.

### Windows

Pre-built binaries are provided on the [releases
page](https://github.com/savonet/liquidsoap/releases) in a file with a name of
the form `liquidsoap-N.N.N-win64.zip`. It contains directly the program, no
installer is provided at the moment. On Windows, the encoders other than
`%ffmpeg` are disabled, because they cannot be linked together with FFmpeg's
libraries, so that `%ffmpeg` should be used for all encoding, for instance
`%ffmpeg(format="mp3", %audio(codec="libmp3lame"))` for mp3.

Building from source {#sec:build-from-source}
--------------------

Building Liquidsoap from source is intended for developers who need to modify
the code or work on platforms not covered by the available binaries or opam.
It requires an up-to-date OCaml compiler and a number of OCaml libraries and
their C library dependencies.

For detailed and up-to-date build instructions, please refer to the [online
build documentation](https://www.liquidsoap.info/doc-dev/build.html).

Docker image
------------

[Docker](https://www.docker.com/)\index{Docker} images are provided as `savonet/liquidsoap`
on [Docker Hub](https://hub.docker.com/r/savonet/liquidsoap). These are
Debian-based images with Liquidsoap pre-installed, which you can use to easily
and securely deploy scripts. Each tag also exists in a `-minimal` variant (e.g.
`v2.5.0-minimal`), Alpine-based images are provided as
`savonet/liquidsoap-alpine`, and all of them are also available from
`ghcr.io/savonet/`.

Images are tagged with:

- a release version (e.g. `v2.5.0`), which may be updated,
- a git commit SHA (e.g. `a24bf49`), which is permanent,
- a rolling-release tag (e.g. `rolling-release-v2.5.x`), which tracks the latest
  snapshot for that branch.

For example, to pull release `2.5.0`:

```
docker pull savonet/liquidsoap:v2.5.0
```

We refer the reader to the Docker documentation for the way such images can be
used. For instance, you can have a shell on such an image with

```
docker run -it --entrypoint /bin/bash savonet/liquidsoap:v2.5.0
```

By default, the docker image does not have access to the soundcard of the local
computer (but it can still be useful to stream over the internet for
instance). It is however possible to bind the ALSA soundcard of the host
computer inside the image. For instance, you can play a sine (see
[there](#sec:sound-sine)) by running:

```
docker run -it -v /dev/snd:/dev/snd --privileged savonet/liquidsoap:v2.5.0 'output.alsa(sine())'
```

This single line should work on any computer on which Docker is installed: no
need to install opam, various libraries, or Liquidsoap, it will automatically
download for you an image where all this is pre-installed (if it does not work,
this probably means that docker does not have the rights to access the sound
device located at `/dev/snd`, in which case passing the additional option
`--group-add=audio` should help).

Versions and releases {#sec:versions}
---------------------

In order to be as clear as possible on the evolution of Liquidsoap, it uses semantic versioning, which means that each number in the version has a different meaning. Namely, version identifiers consist of three numbers and are of the form

```
<major_version>.<minor_version>.<bugfix_version>
```

They are handled as follows.

- `major_version` is bumped for major changes (paradigm shifts, major
  implementation changes). Versions with different major numbers *are*
  incompatible.
- `minor_version` is bumped for minor changes (new operators, renames, new
  modules). Versions with different minor numbers *may be* incompatible.
- `bugfix_version` is bumped for bugfix releases. Only-bugfix-version changes
  *should be* compatible.

We strongly recommend maintaining a staging environment to test new versions
before deploying them in production.

### Current release status

The current release status is the following one:

| Branch  | Latest release | Supported     | Rolling Release          |
|---------|----------------|---------------|--------------------------|
| `2.5.x` | 2.5.0          | \ding{51}     | `rolling-release-v2.5.x` |
| `2.4.x` | 2.4.7          | (sunset)      | `rolling-release-v2.4.x` |
| `2.3.x` | 2.3.3          | \ding{55}     | none                     |

This means that all developments and new features are brought to the 2.5.x branch. The 2.4.x branch is being sunset: it only receives fixes for a while, which leaves some time to adapt scripts to the new features and language improvements.

### Rolling releases

A rolling release is a snapshot of a current, unpublished release, which may
become the next stable or bugfix release for a given major/minor version. Rolling
release assets may be updated, added, or removed at any time. For permanent,
immutable links to release assets, use
[liquidsoap-release-assets](https://github.com/savonet/liquidsoap-release-assets/releases).

### Supported operating systems for pre-built binaries

| OS      | Supported releases                   | Architectures       | Notes                            |
|---------|--------------------------------------|---------------------|----------------------------------|
| Debian  | stable (`trixie`), testing (`forky`) | `amd64`, `arm64`    |                                  |
| Ubuntu  | LTS (`resolute`), latest (`plucky`)  | `amd64`, `arm64`    |                                  |
| Fedora  | latest (45)                          | `x86_64`, `aarch64` | full codecs need RPM Fusion      |
| Alpine  | `edge`                               | `x86_64`, `aarch64` |                                  |
| Windows | N/A                                  | 64-bit              | `.zip` archive                   |

### Supported FFmpeg versions

The binary packages and the docker images come with their own build of FFmpeg.
If you compile Liquidsoap yourself, the [online build
documentation](https://www.liquidsoap.info/doc-dev/build.html) states the FFmpeg
versions currently supported.

Editor support {#sec:editors}
--------------

Writing Liquidsoap scripts is much more pleasant with a properly configured
editor. The Liquidsoap project provides tooling for syntax highlighting,
code formatting, and more.

### VSCode

The VSCode editor is one of the most popular these days. Support for Liquidsoap is most easily added by installing the [`savonet.vscode-liquidsoap`](https://marketplace.visualstudio.com/items?itemName=savonet.vscode-liquidsoap) extension from the VSCode marketplace. It provides syntax highlighting and automatic code formatting with no additional configuration needed -- just install and start writing.

### Emacs

We also support the Emacs editors (which, historically, was our editor of choice). A mode dedicated to Liquidsoap is provided directly with our code base. If you are using the opam installation method, it can simply be installed with

```bash
opam install liquidsoap-mode
```

### Neovim

For Neovim, syntax highlighting is available via
[`nvim-treesitter`](https://github.com/nvim-treesitter/nvim-treesitter), which has
built-in support for Liquidsoap. Install the plugin with your plugin manager
(e.g. [`lazy.nvim`](https://github.com/folke/lazy.nvim) or
[`vim-plug`](https://github.com/junegunn/vim-plug)), then add to your config:

```lua
require'nvim-treesitter.configs'.setup {
  ensure_installed = { "liquidsoap" },
  highlight = { enable = true }
}
```

Code formatting requires `liquidsoap-prettier` to be installed (see below) and
[`formatter.nvim`](https://github.com/mhartington/formatter.nvim). Once both are
installed, add to your config:

```lua
require("formatter").setup {
  filetype = {
    liquidsoap = {
      require("formatter.filetypes.liquidsoap").liquidsoap_prettier
    }
  }
}
```

With this in place, `:Format` will reformat the current buffer. You can also
map it to a key, for instance:

```lua
vim.keymap.set("n", "<leader>f", ":Format<CR>")
```

If your version of Neovim does not automatically detect `.liq` files, add this
to your config:

```
autocmd BufNewFile,BufRead *.liq set filetype=liquidsoap
```

### Code formatter

The code formatter is available as a standalone `liquidsoap-prettier` binary,
which can be used with any editor or integrated into CI:

```
liquidsoap-prettier --write /path/to/script.liq
```

A [pre-commit hook wrapper](https://github.com/savonet/pre-commit-liquidsoap)
is also available if you want to automatically format scripts on every commit.

Libraries used by Liquidsoap
----------------------------

All names below refer to *opam package names*. Install any of them with
`opam install <name>` and Liquidsoap will be automatically rebuilt with the
corresponding feature enabled. The full list of what is compiled into a
particular binary can be queried with `liquidsoap --build-config`.

Some libraries are always required and compiled in automatically:
`camomile-embedded` (metadata charset recoding), `curl` (HTTP downloads),
`metadata` (tag reading), `mm` (audio and video data handling), `re` (regular
expressions), `uri` (url parsing), `mem_usage` (memory reporting), `magic-mime`
(file-type detection by content) and `xmlm` (XML parsing). Support for the
playlist formats based on XML is therefore always compiled in. The
`liquidsoap-lang` package additionally
pulls `xml-light` and `miniyaml`, so that reading XML and YAML from a script is
always available. The libraries listed below are all optional.

### General

- `inotify`: filesystem watch, to reload playlists automatically when a file
  changes (Linux only; elsewhere, files are checked periodically for changes),
- `lo`: OSC (Open Sound Control) support via liblo, for controlling Liquidsoap
  from phone apps or hardware controllers,
- `osc-unix`: pure-OCaml OSC alternative to `lo`,
- `ssl`: SSL/TLS support for `https://` connections,
- `tls-liquidsoap`: pure-OCaml TLS alternative to `ssl`,
- `irc-client-unix`: IRC chat output,
- `sqlite3`: SQLite database support (useful for playlist logging and history),
- `ctypes-foreign`: required by the libraries which have no OCaml bindings,
  currently NDI video input and output, and the Stereotool processor.

### Input / output

Soundcard input and output:

- `alsa`: ALSA, the low-level Linux soundcard interface, lowest latency,
- `ao`: AO, a cross-platform output-only library,
- `portaudio`: PortAudio, cross-platform input and output,
- `pulseaudio`: PulseAudio, the standard Linux audio server.

Network and device I/O:

- `ffmpeg`: input and output via FFmpeg (files, network streams, devices),
- `jack`: JACK support for low-latency interconnection between audio programs,
- `srt`: transport over the network using the SRT protocol.

Icecast/Shoutcast streaming output is always compiled in (via the `cry`
library, which is bundled with Liquidsoap).

### Sound processing

- `dssi`: DSSI sound synthesis plugins,
- `ladspa`: LADSPA audio effect plugins,
- `lilv`: LV2 audio plugin support via Lilv,
- `samplerate`: high-quality sample rate conversion,
- `soundtouch`: pitch shifting and time stretching.

### Audio file formats

- `fdkaac`: AAC-LC/HE-AAC encoding via the Fraunhofer FDK library,
- `ffmpeg`: encoding and decoding of all FFmpeg-supported formats,
- `flac`: native FLAC encoding and decoding,
- `lame`: MP3 encoding via LAME,
- `mad`: MP3 decoding via MAD,
- `ogg`: Ogg container support,
- `opus`: Ogg/Opus encoding and decoding,
- `shine`: fixed-point MP3 encoding (useful on low-power devices),
- `speex`: Ogg/Speex encoding and decoding,
- `vorbis`: Ogg/Vorbis encoding and decoding.

### Video

- `ffmpeg`: video decoding, encoding, scaling and filtering,
- `theora`: Ogg/Theora video encoding and decoding,
- `camlimages`: decoding of common image formats (JPEG, PNG, GIF, …),
- `frei0r`: frei0r video effect plugins,
- `gd`: text and image rendering via the GD library,
- `graphics`: simple display via the OCaml Graphics library,
- `sdl-liquidsoap`: SDL2 display, font rendering, and image loading (meta-package
  that pulls the correct versions of `tsdl`, `tsdl-ttf`, and `tsdl-image`).

### Memory

- `jemalloc`: jemalloc allocator, which reduces memory fragmentation on long-running
  scripts,
- `memtrace`: memory allocation tracing for diagnosing leaks.

### Monitoring

- `prometheus-liquidsoap`: exposes Liquidsoap metrics (sources, outputs, buffer
  levels, etc.) as a Prometheus endpoint for scraping by monitoring systems.

### Runtime dependencies

These are used by Liquidsoap at runtime if present on the system; they do not
affect compilation:

- `ffmpeg` CLI: used by some operators for external processing (e.g. the
  `ffmpeg:` protocol and the external decoders),
- `awscli`: enables the `s3://` and `polly://` protocols for Amazon Web Services,
- `yt-dlp` (or `youtube-dl`): enables downloading from YouTube and other
  video platforms via the `youtube-dl:` and `youtube-pl:` protocols.
