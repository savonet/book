Full workflow of a radio station {#chap:workflow}
================================

This chapter explains in details the main tools and techniques in order to setup
a webradio. It essentially follows [the introductory chapter](#sec:radio),
but gives much more details about techniques and parameters one can use to
achieve their goals.

Inputs {#sec:inputs}
------

### Playlists

A radio generally starts with a _playlist_, which is simply a file containing a
list of files to be played. The `playlist`\indexop{playlist}
operator does that: it takes as a playlist as argument and sequentially plays
the files it contains. For instance, the script

```{.liquidsoap include="liq/playlist2.liq" from=header}
```

will play all the files listed in the `my_playlist` playlist. The operator also
accepts a directory as argument, in which case the playlist will consist of all
the files in the directory: the script

```{.liquidsoap include="liq/playlist.liq" from=header}
```

will play all the files in the `Music` directory. The format of a playlist generally
consists in a list of files, with one file per line, such as

```
/data/mp3/file1.mp3
/data/mp3/file2.mp3
/data/mp3/file3.mp3
http://server/file.mp3
ftp://otherserver/file.mp3
```

but other more advanced playlist formats are also supported: pls, m3u, asx,
smil, xspf, rss podcasts, etc. Those are generally created by using dedicated
software.

#### Playlist arguments

By default, the files are played in a random order but this can be changed with
the `mode` parameter of `playlist` which can either be

- `"normal"`: play files in the order indicated in the playlist,
- `"randomize"`: play files in a random order chosen for the whole playlist at
  each round (default mode),
- `"random"`: pick a random file each time in the playlist (there could thus be
  repetitions in files).

In the first two modes, the `loop` argument indicates, when we have played all
the files, whether we should start playing them again or not. By default, the
playlist is never reloaded, i.e. changes brought to it are not taken in account,
but this can be modified with the parameters `reload_mode` (which indicates when
we should reload the playlist) and `reload` (which indicates how often we should
reload the playlist). For instance:

- reload the playlist every hour (1 hour being 3600 seconds):
  
  ```{.liquidsoap include="liq/playlist-reload1.liq" from=header to=footer}
  ```

- reload the playlist after each round (when the whole playlist has been played):

  ```{.liquidsoap include="liq/playlist-reload2.liq" from=header to=footer}
  ```
  
- reload the playlist whenever it is modified:

  ```{.liquidsoap include="liq/playlist-reload3.liq" from=header to=footer}
  ```

Playlists can also be reloaded from within the scripts by calling the `reload`
method of a source produced by the `playlist` operator. For instance, reloading
every hour can also be performed with

```{.liquidsoap include="liq/playlist-reload4.liq" from=header to=footer}
```

The `reload` method take an optional argument labeled `uri` in case you want to
specify a new playlist to load.

Another useful option is `check_next`, to specify a function which will
determine whether a file should be played or not in the playlist: this function
takes a request as argument and returns a boolean. For instance, we can ensure
that only the files whose name end in ".mp3" are played with

```{.liquidsoap include="liq/playlist-check.liq" from=header to=footer}
```

The function `check` takes the request `r` given as argument, extracts its uri,
and then returns true or false depending on whether this uri ends with ".mp3" or
not. As another example, we can base our decision on the metadata of the file
as follows:


```{.liquidsoap include="liq/playlist-check2.liq" from=header to=footer}
```

Here, we obtain the metadata with `request.metadata`, and declare that we should
play a file only if its genre is "Rock" (remember that the metadata are encoded
as an association list, as explained in [there](#sec:association-list)).

#### Playing lists of files

One inconvenient of the `check` function is that it is called whenever the
`playlist` operator needs to prepare a new song, presumably because the current
one is about to end. This means that if too many songs are rejected in a row, we
might fail to produce a valid next file in time. Another approach could consist
in filtering the files we want at startup: this takes longer at the beginning,
but it is more predictable and efficient on the long run. This approach is taken
in the following script to play dance music songs:

```{.liquidsoap include="liq/playlist-check3.liq" from=header to=footer}
```

We use `playlist.files` to obtain the list of files contained in our playlist of
interest, then we use `list.filter` to only keep in this list the files which
are validated by the function `check`, and finally we use the `playlist.list`
operator to play the resulting list of files (`playlist.list` is a variant of
`playlist` which takes a list of files to play instead of a playlist). The
`check` function uses `file.metadata` in order to obtain the metadata for each
file `f`: this can take quite some time if we have many files, but will be done
only at the startup of the script.

#### Avoiding repetitions

A common problem with playlists in randomized order is that, when the playlist
is reloaded, it might happen that a song which was played not so long ago is
scheduled again. In order to avoid that, it is convenient to use the `playlog`\indexop{playlog}
operator which records when songs were played and can indicate when a song was
last played. When called, it returns a record with two functions:

- `add` which records that a song with given metadata has just been played,
- `last` which returns how long ago a song with given metadata was last played,
  in seconds.

We can use this to reject, in a playlist, all the songs which have been played
less than 1 hour (= 3600 seconds) ago as follows:

```{.liquidsoap include="liq/playlist-check4.liq" from=header}
```

and thus avoid repetitions when reloading.

Interesting options of the `playlog` operator are:

- `duration` specifies the time after which the tracks are forgotten in the playlog
  (setting this avoids that it grows infinitely by constantly adding new
  tracks),
- `persistency` provides a file in which the list of songs is recorded, which
  allows preserving the playlog across restarts of the script,
- `hash` is a function which extracts the string identifying a file from its
  metadata: by default, we use the filename as identifier, but we could for
  instance use an MD5 checksum of the file by passing the function
  
  ```liquidsoap
  fun (m) -> file.digest(metadata.filename(m))
  ```

#### Single files

If you only need to play one file, you can avoid creating a playlist with this
file only, by using the operator `single`\indexop{single} which loops on one file. This operator
is also more efficient in the case the file is distant because it is downloaded
once for all:

```{.liquidsoap include="liq/single.liq" from=header to=footer}
```

By the way, if you do not want to loop over and over the file, and only play it
once, you can use the operator `once`\indexop{once} which takes a source as argument, plays
one song of this source, and becomes unavailable after that.

```{.liquidsoap include="liq/single-once.liq" from=header to=footer}
```

### Distant streams

The operators `playlist` or `single` make sure in advance that the files to be
played are available: in particular, they download distant files so that we are
sure that they are ready when we need them. Because of this, they are not
suitable in order to play continuous streams (which are very long, or can even
be infinite), because Liquidsoap would try to download them entirely before
reading them.

This is the reason why the `input.http`\indexop{input.http} operator should be used instead in order
to play a stream:

```{.liquidsoap include="liq/input.http.liq" from=header to=footer}
```

This operator works with streams such as those generated by Icecast, but also
with playlists containing streams. It will regularly pull data from the given
location, and therefore should be used for locations that are assumed to be
available most of the time. If not, it might generate unnecessary traffic and
pollute the logs: in this case, it is perhaps better to inverse the paradigm and
use the `input.harbor` operator described below, which allows the distant stream
to connect to Liquidsoap.

#### HLS streams

Streams in HLS format are quite different from the above ones: they consist of a
rolling playlist of short audio segments, as explained in
[there](#sec:HLS). This is the reason why they are handled by a different
operator, `input.hls`\indexop{input.hls}:

```{.liquidsoap include="liq/input.hls.liq" from=header to=footer}
```

<!--
In this protocol the stream is segmented in small files and Liquidsoap will
regularly look for new segments (how often can be controlled by the `reload`
parameter).
-->

<!--
\TODO{polish this: we can use input.ffmpeg}
TODO: the format is optional and usually well detected, the list of supported formats can be obtained with `ffmpeg -formats`

```{.liquidsoap include="liq/input.ffmpeg-hls.liq" from=header to=footer}
```
-->

### Interactive playlists {#sec:request.dynamic}

Instead of having a static playlist, you might want to use your own script to
generate the song which should be played next (e.g. you might fetch requests
from users from the web or a database, or you might have a neural network
deciding for you which song is the best to be played next). In order to proceed
in this way, you should use the `request.dynamic`\indexop{request.dynamic} operator, which takes as
argument a function returning the next song to be played: this function has type
`() -> request?`, meaning that it takes no argument and returns a
request, or `null` when there is nothing to play. For instance, suppose that we have a script called `next-song`, which
echoes on the standard output the next song to be played on the standard
output. A degenerate example of such a script, using the shell, could be

```{include="liq/next-song"}
```

which always returns `test.mp3` as song to be played, but of course you could
use any program in any programming language as long as it outputs the file to be
played on the standard output. We can then query this script in order to play
song as follows:

```{.liquidsoap include="liq/request.dynamic.liq" from=header to=footer}
```

Here, our `next` function executes the above script `next-song`, using the
function `process.read.lines` which returns the list of lines returned by the
script. We then take the first line with `list.hd` and create a request from it using `request.create`. As a variant, suppose that the next song to be
played is present in a file named `song`. We can play it as follows:

```{.liquidsoap include="liq/request.dynamic2.liq" from=header to=footer}
```

The `next` function now reads the contents of the file `song` and creates a
request from it. In the case where the file is empty, there is no song to play,
and we return the value `null` to indicate it. The `retry_delay` parameter of
`request.dynamic` indicates that, in such an event, we should wait for 1 second
before trying again. This example is not perfect: there is a chance that a given
song will be played multiple times if we don't update the file `song` timely
enough: we see a better way of achieving this kind of behavior in next section.

#### The playlist operator

We should mention here that our beloved `playlist` operator is actually
implemented in Liquidsoap, in the standard library, using
`request.dynamic`. Here is a simplified version of the definition of this
function:

```{.liquidsoap include="liq/request.dynamic-playlist.liq" from=header to=footer}
```

When creating the playlist, we first store the list of its files is a reference
`l`, and randomize its order when the `randomize` parameter is true. We then use
`request.dynamic` with a `next` function which returns a request made from the
first element of the list (and this first element is removed from the
list). When the `reload` parameter is true, we reload the list with the contents
of the playlist when it becomes empty.

### Request queues {#sec:request.queue}

In an interactive playlist, the operator asks for the next song. But in some
situations, instead of this passive way of proceeding (you are asked for songs),
you would rather have an active way of proceeding (you inform the operator of
the new files to play when you have some). Typically, if you have a website
where users can request songs, you would like to be able to put the requested
song in a playlist at the moment the user requests it. This is precisely the
role of the `request.queue`\indexop{request.queue} operator, which maintains a
list of songs to be played in a _queue_\index{queue} (the songs are played in
the order they are pushed). A typical setup involving this operator would be the
following:

```{.liquidsoap include="liq/request.queue.liq" from=header}
```

We have both a playlist and a queue, and the radio is defined by using the
`fallback` operator which tries to fetch the stream from the queue and defaults
to the playlist if the queue is empty. The `track_sensitive = false`\index{track!sensitive} method
on the queue instructs that we should play the stream generated by the queue as
soon as it is available: by default, a file-based source waits for the end of
the current track before letting another one take over, as detailed in
[there](#sec:composition).

#### Pushing songs in a queue

You might wonder then: how do we add new songs in the queue?  The role of the
first line is to instruct Liquidsoap to start a "telnet" server, which is
listening by default on port 1234, on which commands can be sent. The queue will
register a new command on this server, so that if you connect to it and write
`queue.push` followed by an uri, it will be pushed into the queue where it will
wait for its turn to be played. In practice this can be done with commands such
as\index{telnet}

```
echo "queue.push test.mp3" | telnet localhost 1234
```

which uses the standard unix tool `telnet` to connect to the server supposed to
be running on the local host and listening on port 1234, and write the command
"`queue.push test.mp3`" on this server, to which it will react by adding the
song "`test.mp3`" in the queue. We refer the reader to [this
section](#sec:telnet) for more details about the telnet server.

If you have multiple queues in your script, you give them names by specifying
the `id` parameter of `request.queue`, which can be any string you want. In this
case, the pushing command will be `ID.push` (where `ID` should be replaced by
the actual identifier you specified), which clearly indicates in which queue you
want to push. For instance, in the script

```{.liquidsoap include="liq/request.queues.liq" from=header}
```

the two queues are respectively called `q1` and `q2`, so that we can push a song
on the second queue by issuing the telnet command "`q2.push file.mp3`".

It is also possible to push a request into a queue directly from Liquidsoap by
using the method `push` of a source defined by `request.queue`, or the method
`push.uri` to push an uri. For instance, consider the following script

```{.liquidsoap include="liq/request.queue-push.liq" from=header}
```

It sets up an auxiliary queue `q`, and uses the function `thread.run` to execute
every minute a function which pushes in to the queue the uri `"say:Another
minute has passed!"`. Because it begins by "`say:`" Liquidsoap will use a speech
synthesis software to turn the text into audio, and we will hear "Another minute
has passed" every minute, over the playlist (the `add` operator plays
simultaneously all the sources in its input list).

A listener sometimes changes their mind, and a request is sometimes a
mistake. The `queue` method of `request.queue` returns the requests which are
still waiting, and the `remove` method takes one of those
requests back out. The `remove_request_id` method does the same from the
request identifier which the telnet server reported when the request was
pushed. On the telnet server itself, the command is `q.remove` followed by that
identifier.

#### Implementation of queues

Incidentally, the function `request.queue` is implemented in Liquidsoap, by
using a list to maintain the queue of requests. Here is a slightly simplified
version of it:

```{.liquidsoap include="liq/request.queue-implementation.liq" from=header to=footer}
```

Internally, it maintains a reference on a list called `queue`. The `next`
function pops the first element of the list and returns it, or `null` if the
queue is empty, and the `push` function adds a new request at the end of the
list. Finally, the source is created by `request.dynamic` with `next` as
function returning the next request. Finally, the source is returned, decorated
with the method `push`.

### Protocols {#sec:protocols}

We have seen that playlists can contain files which are either local or distant,
the latter beginning by prefixes such as "`http:`" or "`ftp:`". A _protocol_\index{protocol} is
a way of turning such a prefixed uri into an actual file. Most of the time it
will consist in downloading the file in the appropriate way, but not
only. Liquidsoap supports many protocols and even the possibility of adding your
own.

For instance, the `youtube-dl` protocol allows the use of the
`yt-dlp`\indexop{youtube-dl} program (or the older `youtube-dl`, by changing
`settings.protocol.youtube_dl.path`) in order to download files from YouTube.

```{.liquidsoap include="liq/youtube-dl.liq" from=header to=footer}
```

when playing such a file, we need to do more than simply connect to some
particular location over the internet, and have to do tricky stuff in order to
fetch the video from YouTube. Similarly, the `say`\indexop{say} protocol uses
text-to-speech software (either `pico2wave`, or `gtts`, or `text2wave` provided
by the festival project) in order to synthesize speech. For instance,

```{.liquidsoap include="liq/say.liq" from=header to=footer}
```

Incidentally, the `prefix` parameter of `playlist` can be used to add a prefix
to every element of the playlist, which is typically useful for protocols. This
means that the following will read out the paths of the files in the playlist:

```{.liquidsoap include="liq/say-playlist.liq" from=header to=footer}
```

Another very useful protocol is `annotate`\indexop{annotate} which adds metadata to the following
song, as in

```
annotate:artist=The artist,comment=Played on my radio:test.mp3
```

In particular, this can be used to add metadata in playlists (which can contain
files beginning with `annotate:`), to specify the usual information such as
artist and title (although those are generally already present in files), but
also internal information such as cue in and cue out time.

#### The process protocol

More powerful, the `process`\indexop{process} protocol allows to launch any command in order to
process files. The syntax is

```
process:<ext>,<cmd>:uri
```

where `<ext>` is the extension of the produced file, `<cmd>` is the command to
launch and `uri` is the uri of a file. In the string `<cmd>`, the substring `$(input)` will be replaced
by the input file and `$(output)` by the output file (a temporary file whose
extension is `<ext>`). For instance, we can convert a file `test.mp3` in stereo
wav (even if the input file is mono) by:

```{.liquidsoap include="liq/process1.liq" from=header to=footer}
```

When playing it, Liquidsoap will first download `test.mp3` into some place (say
`/tmp/temp.mp3`) and then execute

```
ffmpeg -y -i /tmp/temp.mp3 -ac 2 /tmp/temp.wav
```

which will convert it to stereo wav, and then play the resulting temporary file
`/tmp/temp.wav`. The protocol `process` also accepts files of the form

```
process:<ext>,<cmd>
```

in which case only `$(output)` will be replaced in the command. For instance,
the implementation of text-to-speech in Liquidsoap essentially amounts to doing

```{.liquidsoap include="liq/process2.liq" from=header to=footer}
```

which will run

```
echo 'Hello world!' | text2wave > /tmp/temp.wav
```

and play the resulting file.

Beware that such an uri can come from anywhere an uri is accepted. A playlist
which contains a line beginning with `process:` runs the command written on this
line, so you should only play playlists from people you trust, as explained in
[there](#sec:security).

#### Registering new protocols

One of the most powerful features of Liquidsoap is that it gives you the ability
of registering your own protocols. For instance, suppose that we have a program
`find_by_artist` which takes as argument the name of an artist and prints a list
of music files from this artist. Typically, this would be achieved by
looking into a database of all your music files. For instance, we suppose that executing

```
find_by_artist Halliday
```

will print a list of files such as

```
/data/mp3/allumer_le_feu.mp3
/data/mp3/l_envie.mp3
/data/mp3/que_je_t_aime.mp3
```

We are going to define a new protocol named `artist` so that, when playing a
file such as `artist:Halliday`, Liquidsoap will run the above command in order
to find a song. This can be done by using the
`protocol.add`\indexop{protocol.add} operator: its first mandatory argument is
the name of the protocol (here, `artist`) and the second one is a function which
takes as arguments

- a function `rlog` to log the resolution process (you can use it to print
  whatever is useful for you to debug problems during the generation of the file),
- a duration `maxtime` in seconds which the resolution should not exceed (you
  should be careful about it when querying distant servers which might take a
  long time for instance),
- the argument of the request, i.e. what comes after `artist:`,

and returns the uri the request resolves to, or `null` when it cannot be
resolved, and this uri might actually also use Liquidsoap protocols. In our example, we can implement the protocol as

```{.liquidsoap include="liq/add_protocol2.liq" from=header to=footer}
```

We use the `protocol.add` function to register our protocol `artist`, where the
function `artist_protocol` simply returns the first of the files printed by the
command `find_by_artist`. The `doc` parameter is free form documentation for the
protocol and the `syntax` parameter provides an illustration of a typical
request using this protocol (both are only for documentation purposes). Once
this defined, we can finally play songs of any artist by performing requests of
the form

```{.liquidsoap include="liq/single-artist.liq" from=header to=footer}
```

and, of course, an uri such as "`artist:Nina Simone`" could also be used in a
playlist or pushed in a request queue.

<!--
TODO: some other useful predefined protocols:

- s3
- annotate (detailed below)
- There is a [list of
protocols](https://www.liquidsoap.info/doc-dev/protocols.html)
-->

### Soundcard inputs

In order to input sound from a soundcard, you should use functions such as
`input.alsa` or `input.pulseaudio` or `input.portaudio` depending on the library
you want to use for this: the first one is a little more efficient, because it is
closer to the hardware, and the second is more portable and widespread. For
instance, you can hear your voice with

```{.liquidsoap include="liq/mic.liq" from=header}
```

Basically, this script plays the stream generated by `input.alsa`\indexop{input.alsa}. However, we
have to use the `buffer` operator in order to bufferize the stream coming from
the soundcard and deal with synchronization issues between the input and
the output, as detailed in [there](#sec:clocks-ex).

If you want to use a particular device, you should use the parameter `device` of
`input.alsa`, which takes as argument a string of the form `hw:X,Y` where `X` is
the card number and `Y` is the device number. The list of all devices available
on your computer can be obtained with the command

```
aplay -l
```

On my laptop this returns

```
card 0: PCH [HDA Intel PCH], device 0: ALC3246 Analog [ALC3246 Analog]
  Subdevices: 0/1
  Subdevice #0: subdevice #0
card 0: PCH [HDA Intel PCH], device 3: HDMI 0 [HDMI 0]
  Subdevices: 1/1
  Subdevice #0: subdevice #0
```

so that if I want to input from HDMI (the second one listed above), I should use
`hw:0,3` as `device` parameter.

The ALSA operators use a single Liquidsoap frame as their internal buffer by
default, which provides low-latency operation. For instance, you can hear your
voice almost in realtime, with some flanger effect added just for fun:

```{.liquidsoap include="liq/alsa-flanger.liq" from=header}
```

### Distant inputs with harbor {#sec:input.harbor}

Many programs are able to stream to an Icecast server, and we can use those as
an input for Liquidsoap scripts with the `input.harbor`\indexop{input.harbor} operator. This operator
instructs Liquidsoap to run an Icecast-compatible server, called
_harbor_\index{harbor}. Clients can then connect to it, as they would do on any
Icecast server, and the stream they send there is then available as a source in
your script. This can be useful to relay an intermittent live stream without
having to regularly poll the Icecast server to find out when it is available. It
can also be used to have interventions from distant live speakers and DJs: for
instance the [Mixxx](https://mixxx.org/) software can be used to easily make
mixes from home. A typical setup would be

```{.liquidsoap include="liq/input.harbor-full.liq" from=header}
```

In this example, we use the `playlist` source by default, but we give priority
to the `live` source, which is a harbor input, available only when some client
connects to it. Apart from the parameters specifying the port and the password
to use when connecting to the server, the unlabeled argument specifies the
_mountpoint_: this should be specified by the client when connecting, which
means that a same harbor server can simultaneously relay multiple sources, as
long as they use different mountpoints.

#### Sending sound to harbor

In order to test the above script, we need some software which can send streams
using the Icecast protocol to the harbor input. Ours obviously being Liquidsoap,
after having started the above script, you can run the second script

```{.liquidsoap include="liq/input.harbor-client.liq" from=header}
```

which will stream connect to the harbor Icecast server and stream our music
library in mp3 format. Of course, `localhost` should be changed by the name (or
IP) of the server if you are not running the client on the same machine.

Another possibility would be to use the `shout` program which can be used to
directly send music files to Icecast. For instance,

```
cat test.ogg | shout --format ogg --host localhost --pass hackme --mount /live
```

will send the file `test.ogg` to our harbor server.

Yet another possibility consists in using the `darkice` program which captures
the microphone of the computer and sends it to an Icecast server. We can use it
to stream our voice with

```
darkice -c darkice.cfg
```

where `darkice.cfg` is a configuration file specifying the parameters of the
program, such as

```{include="liq/darkice.cfg"}
```

By the way, Liquidsoap can also run a full Icecast-compatible server, which
accepts source clients on any mountpoint and relays each of them to listeners.
It is provided directly by Liquidsoap itself and thus does not require the
installation of an Icecast server. The operator is
`icecast.server`\indexop{icecast.server}, and we describe it with the outputs
in [there](#sec:icecast-server).

#### Securing harbor

Since harbor exposes a server to the internet, you should be serious about
security and think thoroughly about who should be having access to this
server. The fact that the server is programmed in OCaml makes it quite unlikely
that an exploit such as a buffer overflow is possible, but one never knows.

First, the addresses on which harbor listens can be changed with the following
setting:

```{.liquidsoap include="liq/harbor-bind_addrs.liq" from=header}
```

It takes as argument a list of local addresses, the default one `0.0.0.0`
meaning that harbor listens on all the network interfaces of the machine. This
does not filter the clients: in order to accept clients only from some IPs, we
can check their address in the authentication function described below.

In practice, it is often quite difficult to know in advance the IPs of all the
clients, so that the main security is given by the password which is passed as
argument of `input.harbor`: please choose it wisely, and avoid at any means the
default password "`hackme`". Even with a strong password, the security is not
very good: if some client leaks the password or you want to revoke
a client, you have to change it for every client which is not convenient. For
this reason, the authentication can also be done through a function, which is
passed as the `auth` argument of `input.harbor` and is of type

```
({user : string, password : string, address : string, uri : string,
  query : [string * string], method : string, headers : [string * string]})
  -> bool
```

It takes as argument a record describing the client which is trying to log in
and returns whether the client should be allowed or not. The fields of the
record are the following ones:

- `user` and `password` are the credentials sent by the client,
- `address` is the network address of the client,
- `uri` is the url which the client requested, and contains the mountpoint,
- `query` holds the parameters of that url, as a list of key / value pairs,
  which is handy if you prefer a token in the url over a password,
- `method` is the protocol used by the client: `"PUT"` or `"POST"` for an http
  source, `"SOURCE"` for the historical Icecast protocol, `"ICY"` for
  Shoutcast, `"WEBSOCKET"` for a browser sending sound, and `"GET"` for a
  metadata update, so that you can grant streaming and refuse metadata updates
  to the same client,
- `headers` is the list of the http headers sent by the client.

Typically, you would like to call an external script, say
`harbor-auth`,
which will take the username and password as argument and print "`allowed`" if
the user is allowed (such a command would usually look into a database to see
whether the credentials match, and perhaps do additional checks such as ensuring
that the user has the right to connect at the given time).

```{.liquidsoap include="liq/input.harbor-auth.liq" from=header}
```

Here, our function `auth` begins by executing the script `harbor-auth` with the
username and password as arguments. Note that we pass them in the `args`
argument instead of inserting them in the command, so that the user cannot
introduce shell commands in their username for instance (see
[there](#sec:shell-security)). The `process.read.lines` function returns the
list of lines returned by our script and our function returns `true` or `false`
depending on whether this first line is "`allowed`" or not. In this way you
could easily query an external database of allowed users.

The function `auth` can only answer yes or no. When we want to tell the client
why it is refused, for instance so that a DJ understands that the mountpoint is
already in use rather than thinking that their password is wrong, the `accept`
argument of `input.harbor` gives a finer answer. It receives the same record,
after `auth` has granted access, and returns `null` to admit the client, or a
record whose `refuse` field gives the http status and the reason sent back to
the client. For instance, we can refuse the metadata updates, which are sent
with the `GET` method:

```{.liquidsoap include="liq/input.harbor-accept.liq" from=header to=footer}
```

Finally, the clients should be able to determine that they are really connected
with your server and not some hacker's one. The best way to achieve that is to
use SSL certificates. Every harbor operator takes a `transport` argument, which
describes how the connection is made. Pass it an encrypted transport and the
server speaks https:

```{.liquidsoap include="liq/input.harbor-ssl.liq" from=header to=footer}
```

The `http.transport.ssl`\indexop{http.transport.ssl} function is present only if
Liquidsoap has been compiled with SSL support. Its `certificate` and `key`
arguments are both required here. You can omit `key` when the certificate file
also contains the private key. The same transport is accepted by
`output.harbor` and by `harbor.http.register`, so a single transport can be
shared by the whole script. Obtaining a proper SSL\index{SSL} certificate can be
tricky. You may want to
obtain a free certificate from [_Let's Encrypt_](https://letsencrypt.org/).
For local testing, a self-signed certificate can be generated with the
following one-liner:

```
openssl req -x509 -newkey rsa:4096 -sha256 -nodes -keyout server.key -out server.crt -subj "/CN=localhost" -days 3650
```

#### Webcast

For interventions by external collaborators, it can be problematic to have them
perform a "complex setup" such as installing Liquidsoap or run `darkice`. For
this reason, we have developed a protocol which allows streaming sound directly
from the browser, be it from music files or the microphone, without having to
install anything: this protocol is called _webcast_\index{webcast} and we provide a [JavaScript
implementation `webcast.js`](https://github.com/webcast/webcast.js), based on
websockets and on the media recorder API of browsers. It is published on npm as
the `@webcast.js/socket` module, which should be easy to integrate in your own
website. Of course, `input.harbor` has support for it and will accept clients
using the webcast protocol in addition to the traditional Icecast protocol.

A full-fledged website based on this library, called _Webcaster_, [is
available](https://webcast.github.io/webcaster/). It provides a web interface which
looks like this:

![](img/webcaster.png)

As you can see, it allows performing simple DJ interventions: it mixes two
playlists with a crossfader, together with the microphone, and can also stream
the camera. The microphone has a line-in mode, which turns off the voice
processing of the browser (echo cancellation, noise suppression, automatic gain)
when the input is an external mixing desk rather than a voice. The metadata
of the stream can be updated live. The browser encodes the stream, in Opus, AAC
or even lossless PCM depending on what it supports, and Liquidsoap receives it
as any other harbor input, so that the format sent to the listeners is chosen in
our script, as usual. And should you need more, [the source
code is available](https://github.com/webcast/webcaster): the mixing and
streaming part is published on npm as `@webcast.js/webcaster`, so that you can
build your own client on top of it. The destination we should connect to is
given as a URI of the following form:

```
ws://user:password@host:port/mountpoint
```

For instance, with the above harbor input example, we should thus use the URI

```
ws://source:hackme@localhost:8000/live
```

The user and the password have to match the `user` and `password` arguments of
`input.harbor`, and the user is `source` by default. Browsers refuse `ws://`
connections from a page served over https, which is the case of the online
version of Webcaster. You then have to secure the harbor input, as explained
above, and use a `wss://` URI instead, or serve the page of Webcaster yourself
over plain http.

### External inputs

\index{external!input}

In case you are still not satisfied (for instance, if you have very specific
needs or are the proud owner of hardware which is not widely supported), it is
possible to use any program as an input, as long as this program echoes audio on
its standard output either in wav or in raw audio format, with the operators
`input.external.wav` and `input.external.rawaudio`. Here, "raw audio" data
consists in interleaved samples encoded as signed 16 bits little-endian integers
(the use of the wav format is preferable to avoid confusions about the encoding
format). For instance, we can play a sine wave which is generated by the program
`ffmpeg` with

```{.liquidsoap include="liq/input.external.wav.liq" from=header to=footer}
```

or with

```{.liquidsoap include="liq/input.external.rawaudio.liq" from=header to=footer}
```

The argument `cmd` is the program which is going to be executed: here, we use
`ffmpeg`, which is instructed to generate a sine at 440 Hz (`-i
sine=frequency=440`) in stereo (`-ac 2`), encode it in wav (`-f wav`) or raw
format (`-f s16le`), and output it on the standard output (`-`).

#### FFmpeg input

The above examples are only to illustrate the use external programs as input,
but you would not use it with `ffmpeg` in practice because Liquidsoap has
builtin support for it, through the `input.ffmpeg`\indexop{input.ffmpeg} operator. A more natural way
of writing the above to generate a sine through FFmpeg would thus be

```{.liquidsoap include="liq/input.ffmpeg.liq" from=header to=footer}
```

#### JACK input

If the other program has support for it, it is possible to use JACK with the
`input.jack`\indexop{input.jack} operator. This library is dedicated to the communication of audio
data between programs and greater stability and precision is expected than with
the above method. Its use is detailed in [there](#sec:JACK).

<!--
### Distant streams

Sometimes the machine which is producing the sound is not the same as the one
which is producing the stream. For instance, it might be the case that we
capture sound with the help of a computer _A_ located in the physical studio of
the radio, but that the scheduling and encoding is performed by a Liquidsoap
instance on another computer _B_.

#### Using the Icecast protocol

In order to send audio from the first to the second computer, a first
possibility is to use the Icecast protocol:

- computer _B_ sets up an `input.harbor` input on which computer _A_ will send
  its stream using Liquidsoap with an `output.icecast` output (or an external
  tool such as [Ices](https://icecast.org/ices/)), or
- computer _A_ can broadcast an Icecast stream by using an `output.harbor`
  output which computer _B_ will fetch using `input.http`.

This solution is not entirely satisfactory because the sound has to be
compressed (the Icecast protocol does not allow sending uncompressed data such
as wav, it can however send lossless compressed data with the FLAC codec).
-->

#### SRT

In order to transmit a stream between two machines on the same local network,
one can use the Icecast protocol (i.e. `input.harbor` or `input.http`) but this
is not satisfactory: firstly, the has to be compressed (the Icecast protocol
does not allow sending uncompressed data such as wav, it can however send
lossless compressed data with the FLAC codec) and, secondly, it induces much
delay in the stream due to the various buffers used by Icecast.

A much better solution consists in using the SRT\index{SRT} (for _Secure Reliable
Transport_) protocol, which allows reliable data transmission with low latency,
and can be performed using the `input.srt`\indexop{input.srt} operator. A minimal script could be

```{.liquidsoap include="liq/input.srt.liq" from=header}
```

Note that we need to use the `buffer` operator here because SRT uses its own
synchronization mechanism, which is different from the one on the output based
on the Pulseaudio library, see [below](#sec:clocks-ex). The input is not
available unless it receives some stream, which is why we pass `fallible=true`
to the output. We can send such a stream with `ffmpeg` for instance: the script

```
ffmpeg -re -i test.mp3 -f mp3 -c:a copy srt://localhost:8000
```

sends the contents of the `test.mp3` using SRT on the host `localhost` (you
should of course change this if you are connecting to a distant machine) on the
port 8000, which is the default one. The `-re` option ensure that the file is
sent progressively and not all at once. Another option to send an SRT stream is,
of course, to use Liquidsoap. We can use the script

```{.liquidsoap include="liq/output.srt.liq" from=header}
```

to stream our music library to the above SRT input in wav format (you could use
`%mp3` instead of `%wav` to compress in mp3 in order save bandwidth).


Scheduling
----------

Now that we have a wide panel of sources, we need to combine them.

### Fallback {#sec:fallback}

The first way of combining sources is through the `fallback`\indexop{fallback} operator, which
takes as argument a list of sources, and plays the first one which is available,
i.e. can produce some stream. We have already seen examples of this with request
queues ([here](#sec:request.queue)) such as

```{.liquidsoap include="liq/fallback-queue.liq" from=header to=footer}
```

Here, we want to play a song from the request queue when there is one, otherwise
we play songs from the playlist. By default, if we are playing a song from the
playlist and there is a new song in the queue, the operator will wait for the
current playlist song to finish before playing the one from the queue. Both
sources play files, and a source which plays files is not interrupted in the
middle of a track by default. Every source says which of the two kinds it is
through its `composition_type`\indexop{composition\_type} method, whose value is
`"file"` for a playlist or a queue and `"live"` for a microphone or a harbor
input, and Liquidsoap fills that in for us. We can state that the queue should
not wait, by setting its `track_sensitive`\index{track!sensitive} method to
`false`, in which case the song from the queue will be immediately played:

```{.liquidsoap include="liq/fallback-queue-track_sensitive.liq" from=header to=footer}
```

Typically, you would use this to switch to a live show when available

```{.liquidsoap include="liq/input.harbor.liq" from=header to=footer}
```

Here, we do not have to specify `track_sensitive`: a live source such as
`input.harbor` has `track_sensitive` set to `false` already, so it takes over as
soon as the DJ connects, and the song which was playing is faded out first, as
detailed in
[there](#sec:transitions-sources). When the DJ leaves, the music comes back and
starts on a fresh track, rather than resuming the song which had been
interrupted half-way through. The way two sources hand over to each other is
decided by the sources themselves, which we detail in [there](#sec:composition).

We can also use this to feature live interventions when someone is speaking on
the microphone

```{.liquidsoap include="liq/blank.strip.liq" from=header to=footer}
```

In this last example, we are using the operator `blank.strip`\index{blank} to make the source
`mic` unavailable when there are at least 2 seconds of silence (the duration is
controlled by the `max_blank` argument, and the `threshold` argument indicates
that we consider anything below -20 dB as silence): in this case, the `fallback`
operator will default to the `music` playlist until someone is speaking again.

In order to make a source `s` always available, it is quite common to stream
blank when the source is not available, i.e. re-define the source

```{.liquidsoap include="liq/fallback-blank.liq" from=header to=footer}
```

with a fallback on blank. Since this is quite common in scripts, the function
`mksafe`\indexop{mksafe} is defined in the standard library as a shorthand, and the above is
equivalent to writing

```{.liquidsoap include="liq/mksafe-shorthand.liq" from=header to=footer}
```

#### Starting on a fresh track

We have just claimed that the music starts on a fresh track once the live show
is over, and it is worth saying why. When a source which plays files is
interrupted in the middle of a track, it is told about it and skips what was
left of that track, so that it has something clean to offer the next time it is
selected. Had it not been interrupted, there would be nothing to skip and
nothing to fade, and the handoff would simply happen at the boundary. The source
decides this for itself, through the `on_leave` method which we describe in
[there](#sec:composition).

There is a related question on the other side of the switch. Our DJ connects,
the harbor input sends a metadata announcing the show, the network drops for a
second and the DJ reconnects. Without help, our listeners would see the title of
the show once and then nothing. The `replay_metadata`\index{metadata!replay}
method takes care of that: when a source is selected, its latest metadata is
sent again into the stream, so the show is announced at every reconnection.
`replay_metadata` is `true` by default and the replayed metadata never
overwrites a value which the source provides itself. Set `replay_metadata` to
`false` on a source whose metadata should only be announced once.

### Switching and time predicates

Another way of selecting a source among multiple ones is the
`switch`\indexop{switch} operator. It takes as argument a list, whose elements
are pairs consisting of a predicate and a source. Here, each
_predicate_\index{predicate} is function taking no argument an returning a
boolean (it is of type `() -> bool`) indicating whether the corresponding source
should be played or not: a typical predicate is `{8h-10h}` which is true when
the current time is between 8h and 10h. The `switch` operator will select and
play the first source whose predicate returns `true`.

For instance, supposing that we have two different playlists for night and day,
we could alternate between those depending on the hour with

```{.liquidsoap include="liq/switch.liq" from=header to=footer}
```

Here also, the `track_sensitive`\index{track!sensitive} method of each source controls whether a
change of source only occurs at track boundaries (which is what two playlists do
by default) or as soon as possible, as we detail in [there](#sec:composition).

If you want to make sure that there is always something to play, the condition
of the last source should always be true, i.e. you can use `{true}`. For
instance,

```{.liquidsoap include="liq/switch2.liq" from=header to=footer}
```

will have two special programs on the morning and the evening, and will default
to the `music` playlist at other times. We thus obtain the same behavior as if
we had used a `fallback` operator:

```{.liquidsoap include="liq/switch2-fallback.liq" from=header to=footer}
```

#### Time predicates {#sec:time-predicates}

\index{time!predicate}
\index{predicate!time}

In the above examples, `{0h-7h}` is a _time predicate_: it is something which is
`true` or `false` depending on the current time. Some other examples of time
predicates are

-------------   -------------------------------------
`{11h15-13h}`   between 11h15 and 13h
`{12h}`         between 12h00 and 12h59
`{12h00}`       at 12h00
`{00m}`         on the first minute of every hour
`{00m-10m}`     on the first 10 minutes of every hour
`{2w}`          on Tuesday
`{1w-6w}`       from Monday to Friday
`{6w or 7w}`    on weekends
-------------   -------------------------------------

Above, `w` stands for weekday: 1 is Monday, 2 is Tuesday, and so on. Sunday is
both 0 and 7. An interval includes its start and excludes its end:
`{11h15-13h}` stops at 13h00 and `{1w-6w}` stops when Saturday begins. A single
value covers its whole unit: `{12h}` lasts until 12h59.

#### Other predicates

We could also use this operator to manually switch between sources. As an
illustration, supposing that we have two radio streams named `radio1` and `radio2`,
we could use a script such as

```{.liquidsoap include="liq/switch3.liq" from=header-c to=footer-c}
```

where the predicate `p` determines when `radio1` should be played. For instance,
if we want to play it when a file `select-radio` contains "`1`", we could define
it as

```{.liquidsoap include="liq/switch3.liq" from=header-a to=footer-a}
```

Another way to achieve this could be use an "interactive boolean", as detailed
in [there](#sec:telnet), and defined instead

```{.liquidsoap include="liq/switch3.liq" from=header-b to=footer-b}
```

The interactive boolean is a sort of reference whose value can be changed over
the telnet by issuing commands such as "`var.set r1 = true`", which sets the
value of the boolean named `r1` to `true`. Therefore, we can switch to radio 1
by typing the command\index{interactive variable}\index{telnet}

```
echo "var.set r1 = true" | telnet localhost 1234
```

and back to radio 2 with

```
echo "var.set r1 = false" | telnet localhost 1234
```

(or directly connecting to the telnet server and issuing the commands, see
[there](#sec:telnet)).

### Adding

Instead of switching between two sources, we can play them at the same time with
the `add`\indexop{add} operator, which takes a list of sources whose sound are to be
added. For instance, if we want to make a radio consisting of a microphone input
together with background music (which is often called a "bed"), we can define

```{.liquidsoap include="liq/add.liq" from=header-b to=footer-b}
```

This will play the two sources `mic` and `bed` at equal volume. By default, the
volume of the output is divided by 2 (because there are 2 sources) in order not
increase the loudness too much. If you want to keep the original volume of the
sources, you should set the `normalize` parameter to `false`:

```{.liquidsoap include="liq/add2.liq" from=header to=footer}
```

but beware that this might result into some clipping if the two sources are
loud, which is never nice to hear, see also [there](#sec:clipping).

As a side note, the operator `add` only adds the sources which are ready. This
means that if `mic` is taken from a harbor input such as

```{.liquidsoap include="liq/add.liq" from=header-a to=footer-a}
```

and the client did not connect or was disconnected, we will hear only the bed,
as expected.

The `add` operator also does something to the tracks and the metadata of its
sources. All the sources play at once, so `add` drops their track marks and
produces one endless track. The metadata of every source are relayed, in the
order they arrive. Our listeners are therefore told about the jingle playing
over the song as well as about the song itself. When only one source should
provide the metadata of the mix, apply `source.drop.metadata` to the others, as
described in [there](#sec:removing-tracks).

#### Weights

The `add` operator also offers the possibility of weighting the sources,
i.e. specifying their relative volume: if we want to hear the microphone twice
as loud as the bed, we should give the microphone twice the weight of the
bed. The weight of each source can be specified in a list passed in the
`weights` arguments. For instance,

```{.liquidsoap include="liq/add3.liq" from=header to=footer}
```

assigns the weight `2.` to `mic` and `1.` to `bed`. This is equivalent to
amplifying each of the sources with the corresponding factor, i.e.

```{.liquidsoap include="liq/add4.liq" from=header to=footer}
```

but more efficient and natural.

### Sequencing

The `sequence`\indexop{sequence} operator allows a behavior which sometimes useful: it takes as
argument a list of sources and plays one track from each source in order, and
finally keeps on playing tracks from the last source. This means that

```{.liquidsoap include="liq/sequence.liq" from=header to=footer}
```

will play one track from `s1`, one track from `s2` and will then keep on
playing `s3`. We will for instance use this in [section below](#sec:transitions)
in order to insert jingles during transitions.

### Jingles and ads {#sec:jingles}

Jingles\index{jingle} are short announcements, generally indicating the name of the radio or
the current show. They are quite important in order for the listener to remember
the brand of your radio and create some familiarity with the radio (the music
changes, but the jingles remain the same). Technically, jingles are not
different from any other music source, but we give here the usual ways of
inserting those, presenting tricks which might be useful in other situations too
(in particular, ads follow basically the same techniques). We suppose here that
we have a source `music` which plays our music and a source `jingles` which
plays jingles: typically, it will be defined as

```{.liquidsoap include="liq/jingles-add.liq" from=header to=footer}
```

where `jingles` is a playlist containing all our jingles.

#### Rotating tracks

The most basic strategy consists in inserting one jingle every _n_ tracks, which
is easily achieved thanks to the `rotate`\indexop{rotate} operator. It takes a list of sources
and selects tracks from them according to the `weight` method of each, which is
detailed in [there](#sec:composition). For instance, in the following script

```{.liquidsoap include="liq/jingles-rotate.liq" from=header to=footer}
```

we leave `jingles` with its default weight of `1` and give `music` a weight of
`4`: this means that we are going to play one jingle, then four music tracks,
then one jingle, then four music tracks, and so on.

The `weight` method is a getter, so we can also give it a function and let the
proportion change while the radio runs:

```{.liquidsoap include="liq/jingles-weight-getter.liq" from=header to=footer}
```

which plays eight music tracks per jingle between midnight and 6am, and four the
rest of the time.

A jingle playlist has another method worth setting, the `single`\index{single}
composition method. When `single` is `true`, `rotate` and `random` refuse to
select the same source for two consecutive tracks, so we never hear two jingles
in a row:

```{.liquidsoap include="liq/jingles-single.liq" from=header to=footer}
```

If you want something less regular, the `random`\indexop{random} operator can be used instead of
`rotate`:

```{.liquidsoap include="liq/jingles-random.liq" from=header to=footer}
```

It is basically a randomized version of the previous source, which will randomly
chose tracks from `jingles` and `music`, the probability of choosing a track
from the latter being four times the probability of choosing a track from the
former.

The `rotate` and `random` operators can also be used to vary the contents of a
source. For instance, if we wanted our `jingles` sources to play alternatively a
jingle, a commercial and an announcement for a show, we could have defined

```{.liquidsoap include="liq/jingles-rotate2.liq" from=header to=footer}
```

The `rotate` and `random` operators count tracks, so they always play a track
until its end. In particular, a live source in the list of `rotate` waits for its
turn, and setting its `track_sensitive` method to `false` changes nothing. When a
DJ should be able to interrupt the music, the live source should be placed in a
`fallback` around the rotation:

```{.liquidsoap include="liq/rotate-live.liq" from=header to=footer}
```

As soon as the DJ connects, the current song or jingle is faded out and we hear
`live`. When the DJ leaves, the rotation starts again with a new track.

#### Playing jingles regularly

Another approach for jingles consists in playing them at regular time
intervals. This is easily achieved with the `delay`\indexop{delay} operator function which
prevents a source from being available before some time. For instance, we can
play a jingle roughly every 30 minutes with

```{.liquidsoap include="liq/jingles-delay.liq" from=header to=footer}
```

Above, the function `delay` above enforces that, after playing a track, the
`jingles` source will not be available again before 1800 seconds, which is 30
minutes. Therefore, every time the current music track ends and more than 30
minutes has passed since the last jingle, a new one will be inserted. As a
variant, we can add the jingle on top of the currently playing music with

```{.liquidsoap include="liq/jingles-delay2.liq" from=header to=footer}
```

#### Jingles at fixed time

Instead of inserting jingles regularly, you might want to insert them at fixed
time. This is quite a common approach, but a bit tricky to achieve. Suppose
that we want to play a jingle at the beginning of each hour, without
interrupting the current track. One would typically write a script such as

```{.liquidsoap include="liq/jingles-once.liq" from=header to=footer}
```

which states that when the current minute of the time is "00", we should play
the `jingles` source. But this is not really good: if a track from the music
source starts at 11h58 and ends at 12h01 then no ad will be played around
noon. In order to accommodate for this, we are tempted to widen the time
predicate and replace the second line with

```{.liquidsoap include="liq/jingles-once2.liq" from=header to=footer}
```

Well, this is not good either: if a track of the music source ends at 12h01, we
now hear a jingle as expected, but we actually continuously hear jingles for 14
minutes instead of hearing only one. In order to fix this, we are tempted to use
the `once`\indexop{once} operator and change the line to

```{.liquidsoap include="liq/jingles-once3.liq" from=header to=footer}
```

This is not good either: `once(jingles)` plays only one track from `jingles`,
but during the whole execution of the script. This means that our script will
only work as expected on the first hour, where we will correctly hear one
jingle, but on the following hours we will hear no jingle because one has
already been played. An acceptable solution consists in using `delay` to ensure
that we should wait at least 30 minutes before playing another jingle and
replace the second line by

```{.liquidsoap include="liq/jingles-once4.liq" from=header to=footer}
```

it says that we should play a jingle in the first quarter of every hour and not
more often than once every half hour, and achieves precisely what we want. Note
that anything from `900.` (15 minutes) to `2700.` (45 minutes) would be
acceptable as argument for the `delay`.

As a last remark, if we want to play the jingle exactly at the top of the hour,
and interrupt the currently playing song if necessary, it is enough to say that
the jingles are not willing to wait for a track boundary:

```{.liquidsoap include="liq/jingles-once5.liq" from=header to=footer}
```

By the way, `once` takes a source. When what we have is a request, for
instance one created with `request.create`, the
`request.once`\indexop{request.once} operator plays that request once and then
becomes unavailable.

#### Jingles at fixed time: alternative approach

In the previous example, an alternative approach instead of using the `delay`
operator, consists in using the `predicate.once`\index{predicate!once} function. It takes a predicate
`p` as argument, and returns a predicate which is true only once each time `p`
is continuously true. In case it helps, we have illustrated in the following
figure an example of a predicate `p` over time (below) and the resulting
predicate `predicate.once(p)` over time (above):

![](fig/predicate-once.pdf)

This means that `predicate.once({00m-15m})` is a predicate which is true once
between in the first quarter of every hour, and can thus be used to play on
jingle in the first quarter of every hour as follows:

```{.liquidsoap include="liq/jingles-once6.liq" from=header to=footer}
```

As a variant, if we wanted to play a jingle every half hour, we could replace
the second line by

```{.liquidsoap include="liq/jingles-once7.liq" from=header to=footer}
```

As another variant, if we wanted to play 3 jingles, we could write

```{.liquidsoap include="liq/jingles-at_most.liq" from=header to=footer}
```

where `predicate.at_most` is similar to `predicate.once`, but is true a given
number of times instead of only once (its it pointless to play 3 jingles in a
row, but this can be quite useful for ads for instance).

If we want to add the jingle on top of the currently playing music, we can use
the function `source.available` which takes as arguments a source and a
predicate, and makes the source available only when the predicate is
satisfied. We can then add the music with the jingles source made available once
every half hour as follows:

```{.liquidsoap include="liq/jingles-available.liq" from=header to=footer}
```

#### Signaling

As a more advanced use of predicates, we would like to introduce the
`predicate.signal`\index{predicate!signal} function which creates a particular predicate which is false
most of the time, unless some other part of the program sends a "signal", in
which case the predicate becomes true once and then false again, until the next
signal. Concretely, we can use this function to create a predicate `p` by

```{.liquidsoap include="liq/predicate.signal.liq" from=header to=footer}
```

The predicate `p` is false by default, in order to make it true we can send a
signal by calling its method `signal`, i.e. writing `p.signal()`. For instance,
in the script

```{.liquidsoap include="liq/jingles-signal.liq" from=header to=footer}
```

we use `predicate.signal` to create a predicate `p` which controls playing
jingles (if there is no jingle to play we default to the `music` source). We
then use `thread.run` to execute `p.signal()` every 20 minutes (or 1200
seconds). This means that every 20 minutes (or a bit more because we are waiting
for the current track of `music` to end), we will hear a jingle.

Of course, this is not the way one would typically regularly insert jingles, but
this can easily be modified to insert jingles by interacting with the
environment. For instance, we can register a command on the telnet server as
follows:

```{.liquidsoap include="liq/jingles-signal2.liq" from=header to=footer}
```

The function `cmd`, when called with some argument, will run `p.signal()` and
return a string indicating that the jingle has been inserted. We then use the
`server.register` function to instruct Liquidsoap that the function `cmd` should
be called when a user runs the command `insert_jingle` on the telnet
server. This means that if you connect to the telnet server and type
`insert_jingle`, a jingle will be inserted after next track, which could be
quite useful if you are designing some sort of graphical interface for your
radio.

#### Inserting jingles on metadata

We will also see in [next section](#sec:tracks) that the insertion of jingles
can also conveniently be triggered by metadata in sources.

#### Inserting jingles in transitions

Yet another method for inserting transition consists in adding them in
transitions between tracks, this is detailed in [a later
section](#sec:transitions).

Tracks and metadata {#sec:tracks}
-------------------

Liquidsoap has a notion of _track_\index{track} in stream, which is generally used to mark
the boundary between two successive songs. We have seen that many functions to
control the stream (`fallback`, `switch`, etc.) have the ability to detect
tracks and only change stream when a track is over in order not to abruptly
interrupt a playing song (this behavior can be altered by setting the
`track_sensitive` method of a source to `false`, see [there](#sec:composition)).

To every track is associated metadata\index{metadata}, which is information concerning the song
which is going to be played. In Liquidsoap, metadata can actually be present at
any time, and does not have to correspond to a track boundary (we can have
metadata in the middle of a song) although this is generally the case. We have
seen in [there](#sec:association-list) that metadata is generally coded as an
association list: this is a list consisting of pairs of strings, whose type is
thus `[string * string]`. Typically, the metadata `m` for a track will look like

```{.liquidsoap include="liq/metadata.liq" to=footer-a}
```

which indicates that the artist is "Sinatra" and the title is "Fly me". Typical
metadata fields are: `artist`, `title`, `album`, `genre`, `year` and `comment`.

#### Manipulating metadata

In order to retrieve the title in such a list, one can use the notation

```{.liquidsoap include="liq/metadata-get.liq" from=header}
```

which returns the value associated to the field `title` in the metadata `m`, the
empty string `""` being returned in the case where the metadata is not
present. Changing the value of some metadata is simply obtained by putting the
new metadata at the top, by using the function `list.add` or `list.append`. For
instance, we can define a metadata `m'` where the artist has been changed and
the year has been added by

```{.liquidsoap include="liq/metadata.liq" from=header-b to=footer-b}
```

or, if we only want to change the year,


```{.liquidsoap include="liq/metadata2.liq" from=header to=footer}
```

#### Metadata in requests

Metadata are usually stored within files: for instance, mp3 files generally
contain metadata encoded in the ID3v2 format. Typical operators reading files,
such as `playlist`, automatically read those when opening a file. We recall that
it is also possible to add metadata to files in playlists using the `annotate`\indexop{annotate}
protocol. For instance,

```
annotate:artist=The artist,comment=Played on my radio:test.mp3
```

Incidentally, the `prefix` parameter of the `playlist` operator can be used to
add a prefix to every file in the playlist. It can in particular be used to
annotate every file in order to add some metadata. For instance, if we want to
set the metadata `jingle` to `true` for every track in our playlist, we can
write something like

```{.liquidsoap include="liq/playlist-prefix.liq" from=header to=footer}
```

Some music libraries store their metadata beside the files, in a small XML file
with the same name and the `.nfo` extension, as Kodi, Emby and Jellyfin do. A
single call to
`enable_nfo_metadata()`\indexop{enable\_nfo\_metadata}\index{metadata!sidecar}
makes Liquidsoap look for `Foo.nfo` whenever it opens `Foo.mp3`, and merge the
contents of `Foo.nfo` into the metadata of the request. The tags embedded in the
media file take precedence, so you can call
`enable_nfo_metadata()` on a library where only some of the songs have a sidecar.

### Handling tracks {#sec:on-metadata}

Every source has `on_track`\indexop{on\_track} and `on_metadata`\indexop{on\_metadata} methods, which respectively
enforce the execution of a function when a track boundary or metadata occur in
the stream. In both cases, the method takes as argument a function of type

```
([string * string]) -> unit
```

This function will itself be called with the metadata as argument when a track
or metadata occurs.

The `synchronous` parameter controls when the callback runs relative to the
streaming loop, and must always be specified explicitly:

- `synchronous=false`: the callback is dispatched to a background thread
  and does not block the streaming loop. Use this for slow operations such as
  HTTP requests or database writes:

  ```{.liquidsoap include="liq/on-track-async.liq" from=header}
  ```
- `synchronous=true`: the callback runs inline in the streaming loop. It
  must complete very quickly, otherwise the loop falls behind and you will see
  catchup errors in the logs. Use this only for fast work like setting a flag
  or updating a local variable:
  
  ```{.liquidsoap include="liq/on-track-sync.liq" from=header}
  ```

If unsure, you should rather use the asynchronous variant.

The method `on_position` can be used to trigger a callback at a specific
position within the track. It receives as argument both the position (as a float) and the
current track metadata. For instance, to be notified when 30 seconds remain:

```{.liquidsoap include="liq/on-position.liq" from=header}
```

(the `position` argument specifies the number of seconds in the track where the callback should be called, and `remaining` specifies whether we should count from the beginning or to the end of the track).

#### Logging tracks

We can use the `on_track` mechanism to log every song which has gone on air:

```{.liquidsoap include="liq/log-songs.liq" from=header to=footer}
```

We first define a function `log_song` which takes the metadata `m` as argument,
extracts the artist and the title, and appends those to the file
`/tmp/songs`. We then run the method `on_track` of our `music` source to
register this function to be called when there is a new track and that's it! By
the way, if you want a quick and effective way of logging the metadata, we
advise the use the `metadata.json.stringify` function, which will convert all
the metadata at once into a standardized textual representation in
JSON\index{JSON} format:

```{.liquidsoap include="liq/log-songs2.liq" from=header to=footer}
```

#### Logging the next track

It is sometimes convenient to store the metadata for the next song to be played,
for instance to announce it on a website. This is difficult in general because
Liquidsoap does not compute much of the stream in advance. However, if you are
using a playlist, this can be achieved as follows:

```{.liquidsoap include="liq/log-next-song.liq" from=header to=footer}
```

Here, we are (ab)using the `check_next` argument which specifies a function
which is called in order to validate the next song: we register our `log_next`
function which always validates the next song (it always returns `true`), but
logs the metadata of the song in between. This works because, by default, the
`playlist` operator always loads one song in advance (this number can be changed
with the `prefetch` parameter), which will be validated by our `log_next`
function, thus providing us with its metadata.

#### Adding jingles on metadata

The functions `on_track` and `on_metadata` can also be used in order to insert
jingles (or ads) when some metadata is present. For instance, we suppose that we
have a music source `s`, perhaps generated by a playlist: when a track has the
metadata `jingle` set to `true`, we want to play a jingle beforehand. One way to
perform this is\indexop{request.queue}

```{.liquidsoap include="liq/jingles-metadata.liq" from=header}
```

It consists in creating a queue `q` and executing a function `insert_jingle`
when a track is present: this function will look whether the value of the
`jingle` metadata is `true`, and if this is the case it will insert a jingle
(the file `jingle.mp3`) into the queue, which will then be played by a usual
fallback mechanism. As an easy variant of the above script, we can read out the
last song which was played on air, by inserting in a queue a request to read it
using the `say` protocol:

```{.liquidsoap include="liq/jingles-metadata2.liq" from=header}
```

Another approach to insert jingles when particular metadata is present could
consist in using the `predicate.signal` function detailed above to trigger
playing one track of a `jingles` playlist when the metadata is present:

```{.liquidsoap include="liq/jingles-metadata3.liq" from=header}
```

#### Prepending and appending tracks

The logic of the above scripts can be somewhat simplified by the use of the `prepend`\indexop{prepend}
operator: this operator takes as argument a function which is called on every
track, with its metadata as source, and returns a source to be played before the
current track. For instance, we can insert a jingle when the metadata `jingle`
is set to `true` by:

```{.liquidsoap include="liq/jingles-prepend.liq" from=header}
```

The function `insert_jingle` looks at the metadata, and if present returns the
`jingles` source, containing all the jingles, of which one track will be
played. If the metadata is not present, we return `null`, meaning that there
is nothing to insert for this track. The function is then registered with the `prepend`
operator.

Of course, there is a dual operator `append`\indexop{append} which allows appending a track for
every track: contrarily to `prepend`, it inserts the track after the currently
playing track. For instance, we can read the song which we have just played with

```{.liquidsoap include="liq/jingles-prepend2.liq" from=header}
```

### Rewriting metadata

If you want to systematically modify the metadata, you can use the
`metadata.map`\indexop{metadata.map} function which will modify the metadata of
a source: it takes as argument a function and a source, and uses the function to
systematically change the metadata. The type of the function is

```
([string * string]) -> [string * string]
```

it takes the current metadata and returns the new metadata to be inserted. For
instance, we can add the year in the title and a comment into the metadata of
our source `s` with

```{.liquidsoap include="liq/map_metadata.liq" from=header to=footer}
```

Whenever a metadata passes on the source `s`, the function `update_metadata` is
executed with it and returns the metadata to insert. Here, it states that we
should set the title to `"<title> (<year>)"` (where `<title>` is the title and
`<year>` is the year present in the original metadata) and that we should
advertise about Liquidsoap in the `comment` field.

As another example, suppose that your files do not have proper metadata, for
instance, there could be no metadata at all. Even in this case, Liquidsoap will
add some metadata in order to indicate internal information such as the
filename, more details are given in [there](#sec:requests-metadata). We could
thus use the filename as the title as follows:

```{.liquidsoap include="liq/map_metadata2.liq" from=header to=footer}
```

The function `path.basename` gives the filename without the leading path and
`path.remove_extension` removes the extension of the file.

### Removing tracks and metadata {#sec:removing-tracks}

A source carries sound, track marks and metadata, and we can remove the track
marks and the metadata without touching the sound. The operator
`source.drop.track_marks`\indexop{source.drop.track\_marks} takes a source and
returns the same source with the track boundaries removed. Use
`source.drop.track_marks` when a playlist should be heard as one long
uninterrupted program. Similarly,
`source.drop.metadata`\indexop{source.drop.metadata} removes all metadata from a
source, which is useful to "clean up" before inserting our own, as indicated
below.

Both operators are written using a more general function,
`source.tracks`\indexop{source.tracks}, which returns the tracks of a source as
a record: the audio, the video if the source has one, and the `metadata` and
`track_marks` tracks. Dropping the metadata amounts to building a source back
from every track except the `metadata` one. We use `source.tracks` again in
[this chapter](#chap:video) to assemble a source out of pieces of other ones,
and the tracks themselves are described in [there](#sec:source-type).

### Inserting tracks and metadata

Every source exposes an `insert_metadata` method whose type is

```
(?override : bool, ?new_track : bool, [string * string]) -> unit
```

It takes the metadata to insert into the stream, plus two arguments:

- `new_track` indicates whether a track should be inserted along with the
  metadata (by default, it is not the case),
- `override` decides what happens when the source provides a value for the same
  field at the same moment (`true` by default, in which case the inserted value
  is used). Set `override` to `false` to keep the value provided by the source,
  which is what we want when we insert a default value.

For instance, suppose
that we have a source `s` and we want to set the title and artist metadata to
"Liquidsoap" every minute. This can be achieved by

```{.liquidsoap include="liq/insert_metadata.liq" from=header to=footer}
```

Here, we use `thread.run` to regularly call a function which will insert
metadata by calling `s.insert_metadata` directly on the source.

Similarly, we can add a telnet command to change the title metadata of a source `s` by

```{.liquidsoap include="liq/insert_metadata-title.liq" from=header to=footer}
```

We begin by defining a function `cmd` which takes the title as argument, inserts
it into the stream of `s`, and returns a message saying that the title was
inserted. We then register this command as `set_title` on the telnet server,
as detailed in [there](#sec:telnet): when we enter the command

```
set_title New title
```

on the telnet, the title will be set to "New title". We can do better than one
command per field. The `register_command`\indexop{register\_command} method of a
source registers a command in the namespace of that source, so the command is
named after the source. The
`string.annotate.parse`\indexop{string.annotate.parse} function reads a string
of metadata in the syntax of the `annotate:` protocol, so we do not have to
split the argument by hand. A typical script will contain

```{.liquidsoap include="liq/server.insert_metadata.liq" from=header to=footer}
```

and since we named our source `src`, we can then set the title and the artist by
running the telnet command

```
src.insert title="New title",artist="Liquidsoap"
```

(the argument of the command is of the form `key1="val1",key2="val2",...` and
allows specifying the key / value pairs for the metadata; the quotes around the
values are what lets us put commas and spaces in them).

<!--
### ICY metadata

*ICY metadata* is the name for the mechanism used to update metadata in
icecast's source streams. The techniques are primarily intended for data formats
that do not support in-stream metadata, such as mp3 or AAC. However, it appears
that icecast also supports ICY metadata update for ogg/vorbis streams.

When using the ICY metadata update mechanism, new metadata are submitted
separately from the stream's data, via a http GET request. The format of the
request depends on the protocol you are using (ICY for shoutcast and icecast 1
or HTTP for icecast 2).

Starting with 1.0, you can do several interesting things with icy metadata
updates in liquidsoap. We list some of those here.

You can enable or disable icy metadata update in `output.icecast` by setting the
`icy_metadata` parameter to either `"true"` or `"false"`. The default value is
`"guess"` and does the following:

- set `"true"` for: mp3, aac, aac+, wav
- set `"false"` for any format using the ogg container

You may, for instance, enable icy metadata update for ogg/vorbis streams.

The function `icy.update_metadata` implements a manual metadata update using the
ICY mechanism. It can be used independently from the `icy_metadata` parameter
described above, provided icecast supports ICY metadata for the intended stream.

For instance the following script registers a telnet command name
`metadata.update` that can be used to manually update metadata:

```liquidsoap
def icy_update(v) =
  # Parse the argument
  l = string.split(separator=",",v)
  def split(l,v) =
    v = string.split(separator="=",v)
    if list.length(v) >= 2 then
      list.append(l,[(list.nth(v,0,default=""),list.nth(v,1,default=""))])
    else
      l
    end
  end
  meta = list.fold(split,[],l)

  # Update metadata
  icy.update_metadata(mount="/mystream",password="hackme",
                      host="myserver.net",meta)
  "Done !"
end

server.register("update",namespace="metadata",
                 description="Update metadata",
                 usage="update title=foo,album=bar,..",
                 icy_update)
```

As usual, `liquidsoap -h icy.update_metadata` lists all the arguments
of the function.
-->

### Skipping tracks

Every source has a method `skip`\indexop{skip} whose purpose is to skip the
current track and go to the next one. For instance, if our main source is `s`,
we can hear the first 5 seconds of each track of `s` with

```{.liquidsoap include="liq/source.skip.liq" from=header}
```

We could also easily use this to register a telnet command, but this done by
default with the `playlist` operator: you can always use the `id.skip` telnet
command, where `id` is the identifier of the source, to skip the current song. For instance, with the script

```{.liquidsoap include="liq/source.skip2.liq" from=header}
```

running the telnet command `music.skip` will end the current track and go to the
next one. As another example, let us register skip as an http service: the script

```{.liquidsoap include="liq/source.skip3-full.liq" from=header}
```

makes it so that whenever we connect to the url `http://localhost:8000/skip` the
function `skipper` is called and the current song on the source `s` is abruptly
ended: this is part of the interaction you would typically have when designing a
web interface for your radio. Interaction through telnet and harbor http is
handled in [there](#sec:interaction), so that we do not further detail this
example here.

### Seeking tracks {#sec:seeking}

Every source has a method `seek`\indexop{seek} which takes as argument a number
of second and goes forward this number of seconds. It returns the number of
seconds effectively seeked: it might happen that the source cannot be seeked (if
it is a live stream for instance), in which case the function will always return
0, or we might not be able to seek the given amount of time if we are near an
end of track. For instance, the following script will seek forward 5 seconds
every 3 second:

```{.liquidsoap include="liq/seek0.liq" from=header}
```

It is possible to give a negative argument to `seek`, in which case it will try
to seek backward in time.

### End of tracks

Every source has an `on_position`\indexop{on\_position} method, which calls a
function when the playing position reaches a given point in the track. The
method takes the following arguments:

- `position` is the position, in seconds, at which the function is called,
- `remaining` says how `position` is measured: with `remaining=false` (the
  default) the function is called once `position` seconds have elapsed since
  the beginning of the track, and with `remaining=true` it is called once
  `position` seconds are left before the end of the track,
- `allow_partial` decides what happens when the track ends before `position` is
  reached: with `allow_partial=true` the function is called anyway,
- `synchronous` says whether the function runs in the streaming thread, which
  we explain in [there](#sec:on-metadata).

The function itself receives the position and the metadata of the track. For
instance, the following script will say the title of each song 10 seconds
before the song ends:

```{.liquidsoap include="liq/source.on_position.liq" from=header}
```

You should now recognize a usual programming pattern. The main source is `s`,
which is added to a queue `q`. We call `on_position` with `remaining=true` to
register the handler function `speaker`, which inserts into the queue a request
to say the title.

Keep in mind that the elapsed time is exact, whereas the remaining time is an
estimation, and a good estimation only for sources which play files. The
`fade.out` operator is written using `on_position` in the same way.

<!--
### Submitting tracks

TODO: librefm and lastfm
-->

Transitions {#sec:transitions}
-----------

So far, we have seen that we can easily play several music files sequentially
(for instance with the `playlist` operator) or switch between two sources (using
the `fallback` or `switch` operators). However, the resulting transitions
between two tracks are quite abrupt: one track ends and the other starts. We
often want crossfading transitions between tracks, which means that the volume
of the first track should be progressively lowered and the one of the second
progressively increased, in such a way that we hear the two during the
transition:

![](fig/transition.pdf)

Note that, as figured in the graph above, we don't necessarily want the duration
of the transition to be the same for all tracks: for instance, the transition
should be shorter (or there should even be no transition) for tracks starting or
ending abruptly.

Liquidsoap supports both

- transitions between two distinct sources (for instance, when changing the
  source selected by a `switch`), and
- transitions between consecutive tracks of the same source.

The latter are more tricky to handle, since they involve a fast-forward
computation of the end of a track before feeding it to the transition function:
such a thing is only possible when only one operator is using the source,
otherwise we will run into synchronization issues.

### Cue points

Before discussing transitions, we should first ensure that our tracks begin and
end at the right time: some songs features long introductions or long endings,
that we would like not to play on a radio (think of a Pink Floyd song). In order
to do so, we would rather avoid directly editing the music files, and simply add
metadata indicating the time at which we should begin and stop playing the files:
these are commonly referred to as the _cue in_\index{cue point} and the _cue out_ points.

Liquidsoap uses the metadata `liq_cue_in` and `liq_cue_out` to specify cue
points, in seconds relative to the beginning of the track. Cueing is applied
automatically during request resolution: when a file-based source (such as
`playlist` or `single`) resolves a request, it reads these metadata and seeks
to the correct position before starting playback. There is no need to add any
explicit operator to handle cueing.

For instance, we can use the `prefix` argument of `playlist` to set
`liq_cue_in` to `3.` and `liq_cue_out` to `9.5` for every track:

```{.liquidsoap include="liq/cue-points.liq" from=header to=footer}
```

We will thus play every song of the playlist for 6.5 seconds, starting at
second 3. Cueing can be disabled on a per-source basis if needed:

```{.liquidsoap include="liq/cue-points2.liq" from=header to=footer}
```

In practice, the metadata for cue points would either be hardcoded in the files
or added for each file with `annotate` in the playlist. In a more elaborate
setup, a `request.dynamic` setup would typically also use `annotate` in order to
indicate the cue points, which would be fetched by your own scheduling back-end
(for instance, the cue points could be stored in a database containing all the
songs).

### Fading

In order to have smoother transitions, a first way to proceed is to
progressively increase the volume from 0 (the minimum) to 1 (the maximum) at the
beginning of tracks and progressively decrease the volume from 1 to 0 at the end
of tracks: these operations are respectively called _fading in_\index{fade} and _fading out_
and their effect on the volume can be pictured as follows:

![](fig/fade-in-out.pdf)

The operators `fade.in` and `fade.out` respectively fade in and out the source
given as argument. By default, they only do it once: `fade.in` fades in the
beginning of the stream, and `fade.out` starts fading out right away, which is
what we want for a source which is about to end, such as the ending track of a
transition. In order to fade in and out every track of the source, we pass them
`track_sensitive=true`{.liquidsoap}. The `duration` parameter controls the
duration in seconds of the fade: this corresponds to the length of the ramp on
the above figures, by default it takes 3 seconds to entirely change the volume.
The duration can also be set for each track, by passing
`allow_metadata_override=true`{.liquidsoap} as well: the fades are then read
from the metadata of the track, `liq_fade_in` for the duration of the fade in
and `liq_fade_out` for the duration of the fade out. By default, those metadata
are ignored. Finally, the parameter `type` controls the shape of the fade: it
can respectively be `"lin"`, `"sin"`, `"log"` and `"exp"` which will
respectively change the shape of the fade as follows:

![](fig/fade-shapes.pdf)

The default shape is linear (it is the simplest), but the sine fade tends to be
the smoother for the ear. For instance, the script

```{.liquidsoap include="liq/fade.liq" from=header to=footer}
```

will add a sinusoidal fade in of 4 seconds and a linear fade out of 3 seconds to
every track of the source `s`.

### Transitions between successive tracks

In order to have nice transitions between successive tracks of a source, the
simplest way is to use the `crossfade`\indexop{crossfade} operator which takes a source and
performs fading: it fades out the current track, fades in the next track and
superposes the two. In order to crossfade the tracks of a source `s` you can
simply write

```{.liquidsoap include="liq/crossfade.liq" from=header to=footer}
```

et voilà!

The `fade_out`, `fade_in` and `duration` parameters of `crossfade` control the
length in seconds of the fade out, fade in and the total duration of the
transition as figured below:

![](fig/transition-durations.pdf)

In this example, we have a fade out time of 2 seconds, a fade in time of 3
seconds and a fade duration of 4 seconds, which corresponds to the following
script:

```{.liquidsoap include="liq/crossfade2.liq" from=header to=footer}
```

The default values are 3 seconds for fade in and out and 5 seconds for fade:

![](fig/transition-default.pdf)

The total duration should always be longer than the one of the fades, because a
fade cannot last longer than the transition which contains it: Liquidsoap
shortens the fades which do not fit. For instance, with a fade in and out of 3
seconds and a fade duration of 2 seconds

```{.liquidsoap include="liq/crossfade3.liq" from=header to=footer}
```

both fades will last 2 seconds instead of the 3 seconds we asked for.

The fade duration can be changed by setting the `liq_cross_duration` metadata
(and the name of the metadata can be changed in the `override_duration`
parameter).

<!--
This operator needs to compute the beginning of the next track of the source in
advance, which requires that we have full control over the logical time of the
source. For instance, it will work very well with a source generated by a
`playlist` operator, because
-->

#### Duplicate metadata

A crossfade plays the end of one track and the beginning of the next one at the
same time, so the metadata of both tracks pass through the operator, and the
metadata of the starting track often passes twice. Our listeners would then see
the same title announced twice in a row. The `deduplicate` argument, which is
`true` by default, removes those repetitions from the resulting source. Set
`deduplicate` to `false` when your script relies on seeing every metadata.

#### Under the hood: the `cross` operator

In the case you want to customize transitions between tracks, you should use the
`cross`\indexop{cross} operator which allows the fully specify which transition we should
apply.  In fact, the `crossfade` operator is itself programmed in the standard
library using the `cross` operator. This operator takes as argument `duration`
the duration of the fade (whose default value is 5 seconds), a function specifying the
transition, and the source whose tracks should be crossfaded. The type of the
transition function is

```
({metadata : [string * string], db_level : float, source : source},
 {metadata : [string * string], db_level : float, source : source})
-> source
```

It takes two arguments, respectively corresponding to the end of the old track
and the beginning of the new track, which consist in records providing, for
both of them,

- the metadata,
- the loudness in dB,
- the source corresponding to the track,

and returns a source corresponding to the crossfading of the two tracks. For
instance, the usual fading can be achieved with

```{.liquidsoap include="liq/cross.liq" from=header to=footer}
```

The transition function `f` simply adds the source of the ending track, which is
faded out, together with the source of the beginning track, which is faded
in. It is important that we set here the `normalize` argument of the `add` to
`false`: otherwise the overall volume will be divided by two (because there are
two sources) and we will hear a volume jump once the transition is over.

Let us give some other examples of transition functions. If we want to have no
transition, we can use the `sequence` operator to play the end of the old source
and then the beginning of the new source:

```{.liquidsoap include="liq/cross2.liq" from=header to=footer}
```

We could take this opportunity to insert a jingle in between the tracks:

```{.liquidsoap include="liq/cross3.liq" from=header to=footer}
```

where we suppose that `jingle` is a playlist of jingles (the notation
`(x:source)` above means that we impose that `x` should have the type
`source`,i.e. a source without methods; this is unfortunately necessary above
for now, because Liquidsoap otherwise thinks that the function `f` operates on
sources with methods and is not accepted as a valid argument for the `cross`
function). Or we could to all the three at once. Namely, suppose that we have a
jingle and we want to achieve the following:

- we begin by fading out `a` for 3 seconds,
- after 1 second, we start playing the jingle (say that it lasts for 3 seconds),
- after 2 seconds, we start playing `b` which is faded in.

Graphically, this would look like the following:

![](fig/transition-jingle.pdf)

This can be achieved by the following function which is basically adding the old
source faded out, the jingle and the new source faded in:

```{.liquidsoap include="liq/cross4.liq" from=header to=footer}
```

The operators `sequence` are used here to add some blank at the beginning of the
source in order to delay the moment where they are started. The "real" duration
of the fade is 5 seconds, but we set the `duration` parameter to 6 to have 1
extra second for safety. In order to illustrate the use of the `metadata` fields,
suppose that we want to have no transition, but want to insert a jingle when the
metadata `jingle` of the new track is set to `true`. This can be achieved with:

```{.liquidsoap include="liq/cross5.liq" from=header to=footer}
```

Here, we make use of the field `metadata` of `b` which contains the metadata for
the starting track. The `cross` operator does not replay the metadata of either
track into the transition: the metadata of the starting track is already inside
the buffered data which `b.source` plays, and the metadata of the ending track
was announced when that track started. A transition which needs a value from
the metadata, such as a fade duration, must therefore read it from the
`metadata` field, as we do here, rather than register a metadata handler on
`a.source` or `b.source`. For the fade durations, this is done by the
`cross.plan` operator, which we present [below](#sec:cross-plan).

When we skip a track, there is no transition: the `cross` operator drops what it
had buffered of the skipped track and the next track starts at once. A track
which is shorter than `duration`, such as a jingle, is crossed over its whole
length, so watch out for that one if your jingles are shorter than your
crossfades.

Finally, in order to have the end of a track and the beginning of the next one
at hand at the same time, `cross` runs its source in a clock of its own, which
is allowed to run ahead of the rest of the script. The setting
`settings.clock.child.max_buffer` caps how far ahead, in seconds (10 by
default). Clocks are the subject of [a later section](#sec:clocks-ex).

#### Crossfading according to loudness

A gentle fade suits a ballad and ruins a track which ends on a beat. The
`db_level` fields are there for that: they give the power of the two tracks, in
decibels, measured over the `width` seconds around the transition (2 by
default). We can read them and pick a different transition for each pair of
tracks. When both tracks are loud, we play them one after the other with no
transition at all:

![](fig/transition-no.pdf)

When the starting track is loud and the ending one is not, we fade the ending
track out and let the starting one come in at full volume:

![](fig/transition-left.pdf)

And in the remaining cases, we apply the usual crossfade:

![](fig/transition-default.pdf)

Which gives the following transition function:

```{.liquidsoap include="liq/cross-smart.liq" from=header to=footer}
```

The threshold of -15 dB is ours to choose, and you should expect to spend an
evening adjusting it on your own music.

### Autocue {#sec:autocue}

Finding the right crossfade duration for each track by hand is tedious. A fast
track needs a shorter fade than a slow one, some tracks begin with two seconds
of silence, and some end on a fade which is already there. Liquidsoap can
measure all of this for us: this is the _autocue_\index{autocue} mechanism,
which analyzes the beginning and the end of every track for silence and for
energy, and sets the `liq_cue_in`, `liq_cue_out`, `liq_fade_in`, `liq_fade_out`
and `liq_cross_duration` metadata accordingly. The `crossfade` operator then reads
those metadata, as we have seen above, and our transitions follow the music
without us having annotated a single file:

```{.liquidsoap include="liq/autocue.liq" from=header}
```

The only new line here is
`enable_autocue_metadata()`\indexop{enable\_autocue\_metadata}, which must come
before the sources it should apply to. It requires the FFmpeg
bindings. By default the values computed by autocue take precedence over the
tags of the file and over the annotations of the request, which you can change
with `settings.autocue.metadata.priority`. However, a track whose metadata
already gives its cue or fade points, such as `liq_cue_in` or `liq_fade_out`, is
not analyzed at all: the points we chose by hand are kept, and the metadata
`liq_disable_autocue` disables the analysis explicitly.

The analysis happens when the request is resolved, which is to say just before
the track is played, and it costs a peak of CPU and of memory for every single
track. On a small machine, or with a large library, you will want to run the
analysis once and for all instead, store the result in the files, and let
Liquidsoap read it. Because the analysis takes time, `enable_autocue_metadata`
sets `settings.request.prefetch` to `2`, so that two requests rather than one
are prepared in advance.

Autocue can also be applied to one file at a time, rather than to everything the
script plays, with the `autocue:`\index{protocol!autocue} protocol:

```{.liquidsoap include="liq/autocue-protocol.liq" from=header to=footer}
```

which is useful with the `prefix` argument of `playlist`, as we will see for
the `replaygain:` protocol in [there](#sec:replaygain).

#### Autocue with custom transitions {#sec:cross-plan}

The transition functions we wrote above with `cross` call `fade.out` and
`fade.in` without any duration. They always fade for 3 seconds, and ignore the
fade durations computed by autocue. In order to use those, a transition function
should call two operators:

- `cross.plan`\indexop{cross.plan} takes the two tracks and computes when each
  fade starts and how long it lasts, from the `liq_fade_in` and `liq_fade_out`
  metadata of the tracks (and 3 seconds for a track without them),
- `cross.apply`\indexop{cross.apply} takes the result of `cross.plan` and the
  two tracks, and returns the source with the two tracks faded and added.

The function `fun (a, b) -> cross.apply(cross.plan(a, b), a, b)`{.liquidsoap}
is thus the transition of `crossfade`. The plan is a record, and we can change
its fields before applying it. For instance, suppose that we want the fades of
autocue, except that a loud track should start at full volume:

```{.liquidsoap include="liq/cross-plan.liq" from=header to=footer}
```

The function `f` first computes the `plan`. When the starting track `b` is loud,
it sets the `fade_duration` field of `plan.starting` to 0, which removes the
fade in, and keeps the rest of the plan: the track `a` still fades out as
autocue decided. Otherwise, the plan is applied unchanged.

The field `plan.starting` also contains `start`, the time at which the starting
track begins, and `plan.ending` contains `fade_start`, the time at which the
ending track begins to fade out. Both are in seconds from the beginning of the
transition.

#### Custom autocue implementations

You might already have an analysis engine you trust, a loudness tool or a remote
service which knows your catalogue. Register it with
`autocue.register`\indexop{autocue.register} and Liquidsoap will call it instead
of its own:

```{.liquidsoap include="liq/autocue.register.liq" from=header to=footer}
```

The function receives the file name, plus `file_metadata`, the tags embedded in
the file, and `request_metadata`, the annotations attached to the request by the
`annotate:` protocol or by a playlist prefix. It returns a record with four
required fields, `cue_in`, `cue_out`, `fade_in` and `fade_out`, all in seconds,
and a handful of optional ones: `start_next` says when the next track should
start, `amplify` is a gain such as `"-3 dB"`, `fade_in_type` and `fade_out_type`
are fade shapes such as `"lin"` or `"log"`, `fade_in_curve` and `fade_out_curve`
are the parameters of those shapes, and `extra_metadata` is a list of key /
value pairs to add to the track. Returning `null` means that this
implementation has nothing to say about this file.

The setting `settings.autocue.preferred` names the implementation to use when
several of them are registered:

```{.liquidsoap include="liq/autocue-preferred.liq" from=header to=footer}
```

### Transitions between different sources {#sec:transitions-sources}

The operators which allow switching between different sources (`switch`,
`fallback`, `rotate` and `random`) also allow specifying the transitions to be
applied when switching from one source to the other. It is the source which is
being _entered_ which decides how this should be done, through its
`on_select`\indexop{on\_select} method, one of the composition methods detailed
in [there](#sec:composition). A _transition_\index{transition} is thus described
by a function which receives the source which is ending, the source which is
starting, and returns the source which should be played during the handoff.

By default, this function plays the starting source right away, and fades the
ending source out below it, over at most one second. We can change this duration
globally with

```{.liquidsoap include="liq/max_fade.liq" from=header}
```

When the ending source has less than `max_fade` seconds left, the fade lasts as
long as what is left, so that it ends with the track. Both behaviors only apply
when the source being left carries audio and nothing else. Video streams and
encoded audio, such as the one produced by `ffmpeg.copy` and described in
[there](#sec:encoded-streams), cannot be mixed, so those switch immediately
instead. And when no source was interrupted, the function returns the starting
source: this is why `on_select` is given `ending` as a nullable source, `null`
meaning that the previous source had reached the end of a track or had become
unavailable.

If you prefer the switch to happen at once, with no fade, the standard library
provides the function which was doing exactly that before the fade became the
default:

```{.liquidsoap include="liq/legacy_on_select.liq" from=header to=footer}
```

The `source.composition.legacy_on_select`\indexop{legacy\_on\_select} function
returns the starting source, after replaying its metadata. Our beloved `mksafe`
uses `source.composition.legacy_on_select`, so that a source which runs out of
data is replaced by silence without a fade.

In order to illustrate this, suppose that we have two sources: `live` which is a
live source available from time to time (for instance, a DJ connecting to an
`input.harbor` source) and `music` which is a local music source (for instance,
a playlist). We want to enhance our setup and have transitions such that

- when we switch to the live source, we want to hear "And now the live show!"
  while the sound of the live source progressively fades in,
- when we switch back to the music source, we want to hear a jingle and then the
  music source.

This will be achieved by implementing two dedicated transition functions:

- the first one, `to_live`, adds a request to say the text once to the source
  which is starting, which contains the beginning of the live show,
- the second one, `to_music`, uses the operator `sequence` to play a jingle and
  then the source which is starting.

Each of them is then given to the source it introduces. Neither of them needs
the source which is ending, so we only name the field we are interested in and
let the others be:

```{.liquidsoap include="liq/fallback-transition.liq" from=header to=footer}
```

Beware that whatever we return keeps pulling from the ending source for as long
as we let it, and that the ending source is only released once nothing pulls
from it any more. If we blend the ending source in with `add`, which never stops
asking for more, we should bound the ending source with `max_duration`.
Otherwise the ending source is never released and never skips its interrupted
track.

Two more things are worth knowing about transition functions. They run in the
streaming thread, so they should be kept cheap: no blocking call, no access to a
file or to the network. And they run on every single selection. A transition
function which registers a callback on the ending or the starting source would
therefore register it again at every selection, on sources which live much
longer than the transition does. Every registration returns a
`release`\indexop{release} function, which unregisters the callback, and
Liquidsoap calls `release` for us at the end of the selection. The function
doing so is `source.collect_callback_releases`, and you can use it yourself
whenever you call the same function twice on the same sources.

Finally, the counterpart of `on_select` is `on_leave`\indexop{on\_leave}, which
belongs to the source which is being _left_ and is called once that source has
been released. The `on_leave` method is told whether the source finished its
track or was cut into, which is what the default behavior uses in order to
decide to skip a half-played track, as we have seen in [there](#sec:fallback).

### Smooth add

We have seen earlier that we could insert a jingle every 30 minutes in a stream
with by adding to the main `music` source a track of `jingle` as follows:

```{.liquidsoap include="liq/smooth_add.liq" from=header}
```

If we want to fade the jingle instead of adding it abruptly when available, we
could use the above functions to program our fades. But fortunately, this is
already programmed for us in the standard library, with the `smooth_add`\indexop{smooth\_add}
function. It takes as argument a `special` source which is available from time
to time (the jingles in our case), a `normal` source which is usually available
(the music source in our case) and, whenever a track of `special` is available
adds it on top of `normal` with a faded transition. The argument `duration`
controls the duration of the transition (1 second by default) and the parameter
`p` controls the proportion of the normal source in the mix (0.2 by default with
means 20% normal source and 80% special source). In the above script, we could
use it by replacing the penultimate line by

```{.liquidsoap include="liq/smooth_add2.liq" from=header to=footer}
```

Signal processing {#sec:signal-processing}
-----------------

Now that we have seen the ways of generating sound, we should see ways to shape
the sound.

<!--
The authors of the book have to admit that they are not specialists
of signal processing and what we describe below are the common uses\TODO{feel
free to comment}
-->

### Amplification {#sec:amplification}

The first basic sound effect is _amplification_, i.e. raising or lowering the
volume of a source. This is basically achieved with the `amplify`\indexop{amplify} operator which
takes a float coefficient and a source, and amplifies the sources by the
coefficient. For instance, we can halve the loudness of a source `s` by

```{.liquidsoap include="liq/amplify.liq" from=header to=footer}
```

As for most parameters of audio effects, `amplify` also accepts getters as
coefficients, which allow modifying the value dynamically. For instance, we
could use an interactive variable for the amplification parameter:

```{.liquidsoap include="liq/amplify-interactive.liq" from=header to=footer}
```

this would allow changing the value of the amplification on the telnet using the
command

```
var.set main_volume = 1.2
```

We could also fetch the value of the volume from the contents of the `volume`
file as follows:

```{.liquidsoap include="liq/amplify-file.getter.liq" from=header to=footer}
```

The `file.getter.float` regularly looks at the contents of the file `volume` and
returns an updated value. Such mechanisms could be handy to provide the user
with a way to adjust his volume for a live show using a graphical interface.

The `amplify` parameter also support setting the amplification coefficient using
metadata: if the metadata `liq_amplify` is specified then its value will be
taken as coefficient for current track (the name of the metadata itself can be
changed with the `override` parameter `amplify`). This value can either be
specified as a float coefficient (such as `0.7`) or in decibels (such as `-3.10
dB`).

#### ReplayGain {#sec:replaygain}

In particular, `amplify` is quite useful if you want to have all your audio
files playing at the same loudness, without having to re-encode them: we can
simply amplify each track differently based on a metadata in order to have more
homogeneous loudness. There is a standard way of computing the required
amplification factor, called _ReplayGain_\index{ReplayGain}, which takes in account the human
perception of the sound in order to suggest a volume correction, thus ensuring a
comfortable, consistent listening experience. Many tools are available to
precompute this value and store it as a metadata in the file, for instance

```
loudgain -s i file.mp3 
```

will add the `replaygain_track_gain` metadata to `file.mp3` and set it to a
value such as `-1.69 dB` indicating that we should lower the volume by 1.69
decibels (which amounts to performing an amplification by 0.82) in order to
reach a standard volume. If we assume that our files are tagged in this
(standard) way, we can use the `amplify` operator to apply the gain correction
as follows:

```{.liquidsoap include="liq/normalize_track_gain.liq" from=header to=footer}
```

Several standards compute such a gain (ReplayGain or EBU R 128 for instance),
and properly doing the amplification for each of them becomes tiresome. We
advise you to use the
`normalize_track_gain`\indexop{normalize\_track\_gain} operator instead:

```{.liquidsoap include="liq/normalize_track_gain2.liq" from=header to=footer}
```

The `normalize_track_gain` operator amplifies each track according to a single
metadata, `liq_normalize_track_gain` (the name can be changed with
`settings.normalize_track_gain_metadata`). Whatever computes the gain writes it
into that metadata, and `normalize_track_gain` applies it. The first line of the
script above is what computes the gain:
`enable_replaygain_metadata()`\indexop{enable\_replaygain\_metadata} reads the
`replaygain_track_gain` tag of every file Liquidsoap opens, and computes the
value with FFmpeg when the tag is missing. Pass `compute=false` to only read
existing tags, and `ratio` to say how much faster than real time the computation
may decode the file (50 times faster by default).

Broadcasters generally work in LUFS\index{LUFS} instead, a unit we come back to
[below](#sec:metrics). The function to call is then

```{.liquidsoap include="liq/normalize_track_gain3.liq" from=header to=footer}
```

which measures the integrated loudness of each file and writes the gain needed
to reach `settings.lufs.track_gain_target`, -16 LUFS by default, into the same
`liq_normalize_track_gain` metadata. It also measures the true peak of the file
and lowers the gain when the amplified track would exceed
`settings.lufs.true_peak_max`, which is -1 dBTP by default. The rest of the
script is unchanged: one metadata, one `normalize_track_gain`.

The two functions above analyze every single file the script plays. If you would
rather decide file by file, the protocols
`replaygain:`\index{protocol!replaygain} and
`lufs_track_gain:`\index{protocol!lufs} compute the same values for one request:

```{.liquidsoap include="liq/normalize_track_gain4.liq" from=header to=footer}
```

will play the file `test.mp3`, computing its ReplayGain beforehand, and
correcting its volume. Incidentally, we recall that the `prefix` parameter of
playlists can be used add this protocol to all the files in the playlist:

```{.liquidsoap include="liq/normalize_track_gain5.liq" from=header to=footer}
```

The operation of computing the gain for a given file is a bit costly, so we
strongly advise to perform it once for all for your music files, with a tool
such as `loudgain`, instead of using the above mechanisms.

#### Normalization

The above ReplayGain allows performing _volume normalization_ when playing music
files: we want the loudness to be more or less constant during the stream. For
files this is "easy" because we can compute this information in advance, however
for live streams we have to proceed differently since we do not have access to
the whole stream beforehand. For such situations, the `normalize`\indexop{normalize} operator can
be used: it continuously computes the loudness of a stream and adjusts the
volume in order to reach a target loudness: this operation is sometimes called
_automatic gain control_\index{automatic gain control}. Basically, the sound of a source `s` can be normalized
with

```{.liquidsoap include="liq/normalize.liq" from=header to=footer}
```

Of course, the `normalize` operator takes quite a number of optional parameters
in order to control the way the normalization is performed:

- `target` is the loudness we are trying to achieve for the stream (-13 dB by
  default).
- `up` and `down` respectively control the time it takes to increase the volume
  when the stream is not loud enough and the time it takes to decrease the
  volume when it is too loud (the higher, the more times it takes). Default
  values are respectively 10. and 0.1: we want to quickly lower the volume
  because a sound too loud is irritating (or worse, can damage the user's ear),
  but we increase it more slowly in order not to be too sensitive to local
  variations of the loudness.
- `gain_min` and `gain_max` is the minimum and maximum gain we can apply
  (respectively -12 dB and 12 dB by default, which correspond to an amplification
  by 0.25 and 4): the second is particularly useful so that we do not amplify
  like crazy when the stream is almost silent.
- `threshold` controls the level below which we consider that we have silence
  and do not try to increase the volume anymore.
- `window` is the duration of the past stream we take in account as the current
  volume: default value is 0.5 seconds. Increasing this will make the operator
  less sensitive to local variations of the sound, but also less reactive.
- `lookahead` specifies how many seconds of sound we look at in advance (beware
  that this will introduce that amount of delay in the output stream).
- `lufs`, when set to `true`, measures the loudness in LUFS, as explained
  [below](#sec:metrics), instead of the RMS volume: this is closer to the
  loudness perceived by listeners, and the unit in which streaming platforms
  express their recommendations.

For instance, in the script

```{.liquidsoap include="liq/normalize2.liq" from=header to=footer}
```

we use `normalize` with a window of 4 seconds, which is quite long in order not
to be too sensitive to local variations of sound, and a time of 0.5 seconds to
lower the volume. This results in quite a smooth volume variation, but which
tends to be late: because of the window, we only realize that the sound has gone
up quite some time after it has actually gone up. In order to compensate this,
we use a lookahead of 2 seconds, which makes the normalization base its
decisions on audio 2 seconds in the future. In this way, when the loudness
suddenly goes up, the `normalize` operator will "guess" it in advance and begin
lowering the volume before the peak occurs.

Tweaking the parameters can take quite some time. In order, to ease this, the
`debug` parameter, when set, will print internal parameters of the normalization
(the current loudness, the target loudness, the current gain, and the gain
required to reach target loudness) at the specified interval in the logs. The
messages are printed as debug message, so that you should ensure that you set
the log level high enough to see them:

```{.liquidsoap include="liq/normalize3.liq" from=header to=footer}
```

If you need more custom logging the source exports methods to retrieve the
current loudness (`rms`), volume (`gain`) and volume required to reach the
target loudness (`target_gain`); those are given in linear scale and can be
converted to decibels with `dB_of_lin`. For instance, the script

```{.liquidsoap include="liq/normalize4.liq" from=header to=footer}
```

prints the loudness and volume every second.

Finally, if you need more customization over the operator, you can have a look
at its code and modify it. It is written in Liquidsoap, in the `audio.liq` file
of the standard library.

### Handling silence

Another basic signal-processing feature that everyone wants to have is _blank
detection_\index{blank}. We want at all cost to avoid silence being streamed on our radio,
because listeners generally don't like it and will go away.

#### Skipping blank

Itt might happen that some music file is badly encoded and features
a long period of blank at the end. In this case we want to skip the end of the
song, and this is precisely the role of the `blank.skip` function:

```{.liquidsoap include="liq/blank.skip.liq" from=header to=footer}
```

The parameter `max_blank` specifies how long we want to take before skipping
blank, 2 seconds in our example. Other interesting parameters are `threshold`,
the loudness in dB below which we consider sound as silence, and `min_noise`,
the minimum duration of non-silence required to consider the sound as non-silent
(increasing this value allows considering as blank, silence with some
intermittent short noises).

#### Stripping blank

It might also happen that the DJ has turned his microphone off but forgotten to
disconnect, in which case we want to get back to the default radio stream. To
handle such situations, we cannot use `blank.skip` because we cannot skip a live
stream, but we can resort to the `blank.strip` operator which makes a source
unavailable when it is steaming blank, and is typically used in conjunction with
fallback:

```{.liquidsoap include="liq/blank.strip.liq" from=header to=footer}
```

The `max_blank` parameter states that we wait for 2 seconds of silence before
making the source unavailable and the `threshold` parameter means that we
consider anything below -20 dB as silence. The `min_noise` parameter means that
we require that there is 0.1 s of noise before making the source available
again, so that we still consider as silent a microphone where there is no sound
most of the time, excepting very short noises from time to time (such as a
person walking around).

#### Gating

Sometimes we do want to stream silence, and when we do so, we want to stream
real silence. When you have an input such as a microphone, it generally induces
a small noise, which is almost unnoticeable when someone is talking, but quite
annoying when we hear only that. In order to address this, the `gate`\index{gate} operator
can be used to lower the volume when a source is almost silent. For instance,

```{.liquidsoap include="liq/gate.liq" from=header to=footer}
```

The useful parameters of gate are

- `threshold`: the level (in dB) from which we consider that sound is not
  silence anymore,
- `range`: by how much (in dB) we should lower the volume on "silence",
- `attack` and `release`: the time (in ms) it takes to increase or decrease the
  volume,
- `hold`: how much time (in ms) to wait before starting to lower the volume when
  we did not hear loud sounds.
  
The following pictures both the amplitude of the sound (the squiggling curve)
and the answer of the gate (the thick curve):

![](fig/gate.pdf)

The internal state of the operator can be observed by the exported method `gate`
which provides a value between 0 and 1 indicating whether the gate is "closed"
or "open", i.e. if the volume is currently lowered or not.

### Sound shaping

Now that we have presented the basic effects, which mainly operate on the volume
of the sound, we will now be presenting some more advanced audio effects, which
can be used to make the listening experience more homogeneous and give a "unique
color" to your radio. We however need to begin by explaining one of the
classical issues we have to face when operating on sound: clipping.

#### Clipping {#sec:clipping}

We have indicated that all the audio samples should have a value between -1 and
1 in Liquidsoap. However, if we increase too much the volume of a source be it
manually with `amplify` or in an automated way with `normalize`, it might happen
that we obtain samples above 1 or below -1:

![](fig/clipping1.pdf)

This is not a problem per se: Liquidsoap is perfectly able to handle such values
for the samples. However, when we send such a signal to an output, it will be
_clipped_\index{clipping}: all the values above 1 will be changed to 1 and all the values below
-1 will be changed to -1, in order to conform to the standard range for
samples. Our signal will then look like this

![](fig/clipping2.pdf)

As you can see, this operation is not particularly subtle and, as a matter of
fact it has quite a bad effect on sound. If you want to test it you can try the script

```{.liquidsoap include="liq/clipping-sine.liq" from=header}
```

It plays a sine, whose amplitude is given by the internal time of the source
(`s.time()` is the number of seconds we have played of source `s`). On the first
second, the amplitude will raise from 0 to 1 so that we will hear no
distortion. After second 1, the amplification coefficient will be greater than
1, so that clipping will occur, and it occurs more and more as time goes by. You
should hear that our sine quickly does not sound like a sine anymore: we can
hear high harmonics and the sound gets closer to the one of a square wave (try
the `square` operator if you have never heard one). We will see next section
operators which are useful to mitigate those effects.

In passing, if you insist of performing clipping in Liquidsoap (i.e. restricting
samples between -1 and 1 as described above) you can use the `clip` operator.

#### Compressing and limiting

In order be able to increase the loudness of the signal without the sound
artifacts due to clipping, people typically use _compressors_\index{compressor} which are audio
effects, which leave the signal untouched when it is not very loud, and
progressively lowers when it gets loud. Graphically, the output level given the
input level is represented in the following figure:

![](fig/compressor.pdf)

We can observe that below the _threshold_ the output is the same as the input
(the curve on the bottom left is a diagonal), and that above the threshold, the
output increases more slowly than the input, following a _ratio_ which can be
configured (we have pictured ratios 2:1 and 5:1 to illustrate this). This
operator is implemented in Liquidsoap as the `compress`\indexop{compress} operator. For instance,
the compression of a source `s` above -10 dB at a ratio of 5:1 can be achieved
with

```{.liquidsoap include="liq/compress.liq" from=header to=footer}
```

This operator has a number of useful parameters:

- the `threshold` (in dB) above which we should start compressing,
- the `ratio` of compression (in input dB per output dB, as illustrated above),
- the amplification by `pre_gain` and `gain` of the signal, respectively before
  and after compressing,
- the `attack` and `release` time (in ms), which are the time it takes to
  respectively lower and increase the volume (those operations are generally not
  performed instantly in order to smoothen the variations and make them more
  natural),
- the `knee` (in dB) controls the width of the smoothing around the threshold:

  ![](fig/compressor-knee.pdf)

- the `window` (in seconds) over which the RMS level of the input is computed
  (the default `0.` uses the peak level instead),
- the `lookahead` (in ms), i.e. how much time we look at the signal in the
  future (this is similar to what we already saw for `normalize`).
  
Finally, the `wet` parameter gives the original signal when set to 0 and the
compressed signal when set to 1, and can be useful when configuring compressors,
in order to evaluate the effect of a compressor on a signal.

A typical compressor, will have a ratio from 2 to 5: it will smoothly attenuate
high loudness signals, which allows boosting its loudness while avoiding the
clipping effect. Compressors with higher ratios such as 20 are called
_limiters_: they are here to ensure that the signal will not get out of
bounds. The standard library defines `limit`\indexop{limit}, which is basically a compressor
with a ratio of 20, and can be thought of as a better version of `clip` with
much less sound distortion induced on the sound. For instance, if we get back to
the example we used to illustrate the effects of clipping, you can hear that the
stream sound much more like a sine if we limit it, even when the amplification
is higher than 1:

```{.liquidsoap include="liq/limiting-sine.liq" from=header}
```

Since the `normalize` function is not perfect, it might happen that it produces
a very loud sound for a short period of time. In order to avoid the clipping it
would induce, it is advisable to always pipe the output of `normalize` to a
limiter:

```{.liquidsoap include="liq/normalize5.liq" from=header to=footer}
```

#### Filters

The last basic effect we are going to introduce are _filters_\index{filter}, which only keep
some frequencies of the input signal. There are three main types:

- low-pass filters only keep low frequencies (below a given _cutoff_ frequency),
- high-pass filters only keep high frequencies (above a given _cutoff_
  frequency),
- band-pass filters only keep frequencies between two boundaries.

Ideal filters would have a frequency response as indicated in the following
figures:

![](fig/filter.pdf)

For instance, a low-pass filter would keep all the frequencies below the cutoff
exactly as they were in the original signal, and keep none above. In practice,
the transition between kept and removed frequencies is smother and the actual
filter response of a low-pass filter is rather like this:

![](fig/filter-lp-fo.pdf)

(to be precise, this is the response of a first-order low pass filter, as
implemented in the `filter.rc` operator, with a cutoff frequency of
1000 Hz). Designing filters is an art rather than a science, and this is not the
place to explain it. We will simply mention here that, in practice, using
biquadratic filters is generally a good idea, because they offer good balance
between efficiency and precision. Those are implemented as `filter.iir.eq.*`
operators such as

- `filter.iir.eq.low`: a biquadratic low-pass filter,
- `filter.iir.eq.high`: a biquadratic high-pass filter,
- `filter.iir.eq.low_high`: a band-pass filter obtained by chaining a low- and a
  high-pass biquadratic filter.
  
For comparison, the frequency response of `filter.iir.eq.low` with a cutoff
frequency of 1000 Hz is
  
![](fig/filter-lp-biquad.pdf)

You can observe that it is much sharper than the first-order one, and thus
closer to the ideal filter. The functions `filter.rc` and `filter` are
computationally cheaper (in particular the former) but are of lower quality (in
particular the former): the change of amplitude around the cutoff frequency is
less abrupt for `filter.rc` than for biquadratic filters and `filter` does not
handle well high cutoff frequencies (higher than the quarter of the sampling
rate, which often means around 10 kHz). The `filter.iir.butterworth.*` filter
are of good quality (and their quality can be arbitrarily increased by
increasing their `order` parameter), but require more computations (and the
higher the order is, the more cpu is used).

A typical use of filters is (obviously) to remove unwanted frequencies. For
instance, cheap microphones, often produce noise at low frequencies, which can
be removed using a high-pass filter. This is why the standard library defines
the function

```{.liquidsoap include="liq/mic_filter.liq"}
```

which can be used to perform such a cleaning of the sound by removing
frequencies below 200 Hz.

Another typical use of filters is to increase the frequencies we like. For
instance, increasing bass frequencies makes the sound warmer and thus more
pleasant to listen for background music. If we want to do so, we can extract the
low frequencies (say, below 200 Hz) from a source `s` using a low-pass filter,
amplify them (say, by 6 dB) and add them back to the original sound:

```{.liquidsoap include="liq/bass-boost.liq" from=header to=footer}
```

However, if we do things in this way, the risk is high that we are going to clip
and thus hear saturation from the basses. As explained above, a much more
pleasant solution consists in using a limiter after increasing the volume. In
this way, we can handle a 8 dB increase of the frequencies below 200 Hz without
any problem:

```{.liquidsoap include="liq/bass-boost2.liq" from=header to=footer}
```

This is implemented in the standard library as the `bass_boost` operator, so
that the above can be more concisely written

```{.liquidsoap include="liq/bass-boost3.liq" from=header to=footer}
```

#### Multiband compression

We are now ready to introduce the effect that you were all waiting for, which is
in fact a combination of previous effects: _multiband_ compression\index{compressor!multiband} aka the _big
fat FM radio sound_. This is what is used in most commercial music radios so
that, when you listen to songs in your car without thinking too much, you are
not disturbed by changes in the dynamics of songs. Whether you like it or not,
this can easily be done in Liquidsoap. This is basically achieved by
splitting the signal in various bands of frequencies (using band-pass filters
such as `filter.iir.eq.low_high`), independently compress each of those (using
`compress`), and add them back together (using `add`). In other words, we apply
the same principle as the above "bass booster" to all the spectrum.

For instance, the script

```{.liquidsoap include="liq/compress.multiband.liq" from=header to=footer}
```

defines a `compress` function by specifying values for some of the arguments of
the original one. Liquidsoap warns us that we are hiding the `compress` of the
standard library, which is precisely what we want here: inside the body of our
own `compress`, the name still refers to the original one, so there is no
recursion. It then splits the sound in 5 bands: below 200 Hz, 200 to
800 Hz, 800 to 1500 Hz, 1500 to 8000 Hz and above 8000 Hz. Finally, it applies
compression to each of these bands and adds back the bands.

For convenience, the function `compress.multiband` of the standard library
already implements this: it takes in account the specification of the bands,
which consists in its frequency (this is the higher frequency, the lower one is
taken from the previous band) as well as the threshold, ratio, attack and
release time parameters of the corresponding compressor. The script

```{.liquidsoap include="liq/compress.multiband2.liq" from=header to=footer}
```

is therefore roughly the same as the above one, excepting that we are varying
the parameters for fun. Of course getting the parameters right requires quite
some trial and error, and listening to the results. Below, we describe
`compress.multiband.interactive` which helps much by providing a simple
graphical interface in which we can have access to those parameters.

<!--
Good examples:

- <https://savonet-users.narkive.com/MiNy36h8/have-a-sort-of-fm-sound-with-liquidsoap>
- <https://www.mkpascal.net/2015/10/25/broadcast-audio-liquidsoap.html> and
  <https://github.com/mkpascal/mk_liquidsoap_processing>
- <https://github.com/JamesHarrison/conduit>
- <https://pzwiki.wdka.nl/mediadesign/Liquidsoap>
- <https://gist.github.com/130db/6001343>
- <https://c-mh.fr/posts/radiomino-mise-a-jour>
-->

### Other effects

We have presented the most useful effects above, but some others are available in
Liquidsoap. You are advised to have a look at the documentation to discover
them.

In particular, there are some effects on stereo stream such as left/right
_panning_ (the `stereo.pan` operator) or modifying the width of the signal (the
`stereo.width` operator, which takes a float parameter such that -1 turns the original source
into mono, 0 returns the original source and a value greater than 0 returns the
source with "widened" sound). There are some traditional effects used in music
such as `echo` or `flanger`. And finally, there are some effects which operate
on the pitch of the sound such as `stretch` which reads a source quicker than
realtime thus resulting in high-pitched sounds and the `soundtouch` operator
which is able to perform _pitch-shifting_ and _time-stretching_.

<!--
```{.liquidsoap include="liq/stereo.width.liq" from=header}
```
-->

#### LADSPA and LV2 plugins

In the case where you are not satisfied by the builtin operators, Liquidsoap
support LADSPA\index{LADSPA} and LV2\index{LV2} plugins. Those are standards for signal processing
plugins, for use in any application. Many free plugin packs are available, among
which we recommend

- [Calf Studio Gear](https://calf-studio-gear.org/),
- [Linux Studio Plugins](https://lsp-plug.in/),
- [Steve Harris' plugins](https://github.com/swh/ladspa),
- [Tom's plugins](https://tomscii.sig7.se/tap-plugins/ladspa.html).

Once installed on your system, those plugins will appear has operators named
`ladspa.*` or `lv2.*` (here `*` is replaced by the plugin name). You can use the
command

```
liquidsoap --list-functions
```

to list all Liquidsoap operators and thus discover those which are present in
your installation. You can then use the `-h` option to read the help about a
particular plugin. For instance, if we type

```
liquidsoap -h ladspa.fastlookaheadlimiter
```

we obtain

```
Fast Lookahead limiter by Steve Harris.

Type: (?id : string, ?input_gain : {float}, ?limit : {float}, ?release_time : {float}, source(audio=pcm(stereo), video='a, midi='b)) -> source(audio=pcm(stereo), video='c, midi='d)

Category: Source / Sound Processing
Flag: extra

Parameters:

 * id : string (default: "")
     Force the value of the source ID.

 * input_gain : {float} (default: 0.)
     Input gain (dB) (-20 <= `input_gain` <= 20).

 * limit : {float} (default: 0.)
     Limit (dB) (-20 <= `limit` <= 0).

 * release_time : {float} (default: 0.507499992847)
     Release time (s) (0.01 <= `release_time` <= 2).

 * (unlabeled) : source(audio=pcm(stereo), video='a, midi='b)
```

from which we understand that we have some sort of limiter, whose input gain,
threshold and release time can be configured, and can use it in a script as
follows:

```{.liquidsoap include="liq/ladspa.fastlookaheadlimiter.liq" from=header to=footer}
```

Plugins can be a bit difficult to understand if you have no idea what the plugin
does, in which case the documentation on the author's websites can be useful.

<!-- \TODO{explain that it takes startup time and that loading can be disabled} -->

Many other plugins are provided by the FFmpeg library. They are presented later,
in [there](#sec:ffmpeg-filters), since they are a bit more difficult to use and
you are most likely to use them for video.

#### Stereo Tool {#sec:stereo-tool}

A last possibility to handle your sound is to use software dedicated to
producing high quality radio sound, such as _[Stereo
Tool](https://www.stereotool.com/)_\index{Stereo Tool}, which is supported
through the `stereotool` function. This software is proprietary and you need a
license key to operate (a free version is available though, but it will
introduce regular beeps in the stream). Typically, one would use it to handle a
source `s` with Stereo Tool as follows:

```{.liquidsoap include="liq/stereotool2.liq" from=header to=footer}
```

Above, you should replace the path to the Stereo Tool library, the license key
and the preset (usually, a file ending with the `.sts` extension) by actual
values. Beware, a current limitation is that the processed audio signal is
slightly delayed (roughly between 50 and 100 ms), because the operator has an
internal processing buffer..

### Playing with parameters

We would now like to make a few remarks about the way parameters can be handled
in order to configure sound effects. You will certainly experience that you
quickly face with loads of parameters and, when you want to find the right
values, it can be very tedious to change them in your script, save the file, and
relaunch the whole script in order to listen to the effect.

#### Decibels

Before dealing with parameters themselves, we remind you that there are two ways
to measure amplitude, either _linearly_ or in _decibels_\index{decibel}. The relationship
between the two is not simple: recall from [the beginning of the
book](#sec:audio-processing) that linear _l_ and decibel _d_ measurements are
related by the relations _d_=20 log~10~(_l_) and _l_=10^_d_/20^. What you should
remember is that

- 0 dB is an amplitude of 1,
- subtracting 6 dB amounts to dividing the amplitude by 2,
- adding 6 dB amounts to multiplying the amplitude by 2.

Graphically, the relationship between the linear amplitude and the gain in
decibels is pictured below in both ways:

![](fig/lin-dB.pdf)

In Liquidsoap, the functions `lin_of_dB` and `dB_of_lin` can be used to convert
between the two: the first converts decibels in linear units and the second does
the converse. For instance, we can amplify a source `s` by 4 dB with

```{.liquidsoap include="liq/amplify-db.liq" from=header to=footer}
```

When using operators, you should always check in the documentation the unit for
the amplitudes. Unfortunately, both exist in nature (for instance, `amplify`
takes a linear parameter whereas most effects such as compressors expect
decibels).

#### Getters

Most sound operators take _getters_\index{getter} as arguments, as already explained in [an
earlier section](#sec:getters). For instance, the type of `amplify` is (roughly)

```
({float}, source) -> source
```

The first argument, which corresponds to the amplification parameter, is of type
`{float}` which means that both

- a `float`, or
- a function of type `() -> float`

are accepted. This means that we can either directly provide a value as in

```{.liquidsoap include="liq/amplify.liq" from=header to=footer}
```

or we can provide a function which returns a `float` each time it is called,
which can be different each time. For instance, in the script

```{.liquidsoap include="liq/amplify-time.liq" from=header to=footer}
```

we store in `t0` the time (in seconds) at the startup of the program, define `a`
as the function which returns the difference between the current time and the
startup time (in seconds), and use it as amplification factor for the source
`s`: this means that after running the script for _n_ seconds our source `s`
will be amplified by _n_. We also recall that this can be written more concisely
as

```{.liquidsoap include="liq/amplify-time2.liq" from=header to=footer}
```

and, in fact, we could even directly use the function `time.up` which gives the
time since startup

```{.liquidsoap include="liq/amplify-time3.liq" from=header to=footer}
```

The fact that we can use getters as parameters is quite useful for retrieving
parameters from external sources. For instance, the function `file.getter.float`
has type

```
(?default : float, string) -> {float}
```

It takes as argument a file name (a string) and returns a function which, each
time it is called, returns the float which is contained in the file (and this is
done in an efficient way). This means that the following script

```{.liquidsoap include="liq/amplify-file.liq" from=header to=footer}
```

will amplify the source `s` by the value indicated in the file `volume`: as soon
as you change the value in this file, you will hear a corresponding change in
the volume.

#### Interactive variables: telnet {#sec:interactive-variables}

\index{interactive variable}
\index{variable!interactive}
\index{server}
\index{telnet}

Instead of using files to store parameters as described above, our preferred way
of handling those is with _interactive variables_. These can be thought of as
references whose contents can be changed in various ways. An interactive
variable of type `float` can be created with the function `interactive.float`
(and similarly interactive strings and booleans can be created by
`interactive.string` and `interactive.bool`). This function takes as argument
the name of the interactive variable, which we will use to modify it, as well as
the initial value. For instance, we can amplify a source `s` by an interactive
float named `main_volume` by

```{.liquidsoap include="liq/amplify-interactive.liq" from=header to=footer}
```

A first way to modify such variables is through the telnet server. It can be
started by adding

```{.liquidsoap include="liq/server.telnet.liq" from=header}
```

add the beginning of the script. We can then connect to the telnet server by
typing

```
telnet localhost 1234
```

Here, we suppose that we are on the machine running the script, otherwise
`localhost` has to be replaced by its address. `1234` is the default port for
the telnet server. Then, we can change the value of the interactive variable
`main_volume` to 0.75 by typing

```
var.set main_volume = 0.75
```

to which the server will answer

```
Variable main_volume set.
END
```

We can also retrieve the value of the variable by typing

```
var.get main_volume
```

which will prompt the answer

```
0.75
END
```

The `telnet` command can also read commands to send from its standard input,
allowing to automate the process of setting variables in scripts. For instance,
we can type

```
echo "var.set main_volume = 0.5" | telnet localhost 1234
```

to set `main_volume` in one go.

#### Interactive variables: persistency

One issue with interactive variables is that they are not _persistent_: if we
stop the script and run it again, their values are lost and we get the default
values again. However, this is easily solved by using the
`interactive.persistent` function, which takes a filename and stores the values
of all interactive variables in this file (in JSON format, which should easily
be readable). For instance, if you end the previous script with

```{.liquidsoap include="liq/interactive.persistent.liq" from=header}
```

you will observe that a file `script.params` has been created and its contents is

```
{ "float": [ [ "main_volume", 0.5 ] ], "int": [], "bool": [], "string": [] }
```

which groups the interactive variables by type and, in the `float` group, gives
the value `0.5` for `main_volume`. Moreover, it will automatically be read on
next run of the script, so that interactive variables will keep their values
across executions.

There is one important caveat: the function `interactive.persistent` must be
called _after_ all interactive values have been created (i.e. after all calls to
functions `interactive.float` and similar), otherwise previous values are not
taken in account when restarting scripts. If you do not want to think too much,
follow this simple rule: put any call to `interactive.persistent` toward the end
of the script!

#### Interactive variables: web interface

All this is very nice, but having to go through a telnet interface to change
values is not very user-friendly. Fortunately, we can also get a web interface
for free, simply by typing\indexop{interactive.harbor}\index{harbor}

```{.liquidsoap include="liq/interactive.harbor.liq" from=header}
```

This will run a web server, which is accessible at the url

  `http://localhost:8000/interactive`
  
which can be configured by setting parameters of the function, and allows
modifying the values of the variables. If you connect to it, you will see a
webpage like

<!-- \begin{center}\includegraphics{img/interactive1.png}\end{center} -->

![](img/interactive1.png)

where we can edit in realtime the value of the interactive variable (of course
if we had many variables we would have one line for each of them). If we specify
the minimal and maximal value of the interactive variable (`min` and `max`
parameters of `interactive.float`) we moreover get a slider, and if we moreover
set the `description` it will be displayed. This means that by changing the
declaration of the interactive variable to

```{.liquidsoap include="liq/interactive.float.liq" from=header to=footer}
```

the webpage will change to

![](img/interactive2.png)

In this way you easily get access to a convenient interface for setting your
parameters, and their values can be stored on the long run by using
`interactive.persistent` as explained above.

In order to provide another illustration, suppose that we want to setup a bass
booster for our radio source `s`. The way we are going to design it is by
setting up two interactive variables `f` and `g` for the frequency and the gain

```{.liquidsoap include="liq/bass-boost4.liq" from=header}
```

and tweaking them using the interactive variables webpage which looks like

![](img/interactive3.png)

Once the right values found, they will be stored in the `bb.params` files, but
you could then hardcode them in your script for more resiliency.

As a last example, suppose that we want to set up a multiband compressor. Well,
we could do the same as above for the parameters of `compress.multiband`, but it
becomes quite tedious to create interactive variables for all the parameters of
the function, for each band. Fortunately, the `compress.multiband.interactive`
operator can do this for us: we provide it with the number of bands we want to
have and it creates a `compress.multiband` instance as well as all the
interactive variables for us. For instance, given a source `s`, the script

```{.liquidsoap include="liq/compress.multiband3.liq" from=header}
```

will give rise to the following interface

![](img/interactive4.png)

which allows to easily set up the multiband compressor using our ears and our
mouse. The _wet_ parameter allows to compare the output with and without
compression, as explained below.

#### Interactive variables: OSC

Another way to modify interactive variables is through the OSC\index{OSC} (_Open Sound
Control_) protocol, which is used to communicate values over a local
network. There is plenty of software for your tablet or your phone, which
emulate controllers with loads of sliders and send their values using this
protocol. Each of the sliders has an OSC address, which looks like
"`/the/address`", whose name depend on the software you use. When launching your
software, you should first enter the IP address of the machine you want to
communicate with (in our case, the machine where Liquidsoap is running) and the
port on which we want to communicate (Liquidsoap uses 7777 by default, this can
be changed by modifying the `osc.port` configuration). The function
`interactive.float` takes an `osc` parameter which can be used to specify an OSC
controller to listen to: when set, the variable will change when the
corresponding controller updates its value. For instance, the script

```{.liquidsoap include="liq/amplify-osc.liq" from=header}
```

listens on the port 9000 for OSC events and changes the value of the interactive
variable `a` when a new float value is sent at the OSC address "`/volume`".

<!-- #### Low-level OSC -->

In passing, Liquidsoap also offers some more low-level functions in order to
manipulate OSC values:

- `osc.float` takes an OSC address and an initial value as argument, and returns
  a getter whose value changes when a new value is signaled by OSC:
  
  ```{.liquidsoap include="liq/osc.float.liq" from=header to=footer}
  ```

- `osc.on_float` allows registering a function which is called when a new value
  is received through OSC:
  
  ```{.liquidsoap include="liq/osc.on_float.liq" from=header to=footer}
  ```
  
- `osc.send_float` allows sending values through OSC:
  
  ```{.liquidsoap include="liq/osc.send_float.liq" from=header to=footer}
  ```

Of course, similar functions exist for other types (`osc.on_int`,
`osc.send_bool`, etc.)

#### Comparing dry and wet

In order to test the pertinence of an effect, it is often useful to compare the
sound without and with the effect. The `dry_wet` operator can help with this: it
takes a float parameter, a source with the original sound (the _dry_ source) and
a source with the modified sound (the _wet_ source). When the parameter varies
between 0 and 1, the output varies between the dry and the wet source: with 0
only the dry source is played, with 1 only the wet source is played. For
instance, if we want to test a compressor on a source `s`, we could have a setup
such as

```{.liquidsoap include="liq/dry_wet.liq" from=header}
```

Here, `s` is the original source and `s2` is the source with the compressor
effect applied. By varying the interactive variable `wet`, we can hear how
compression affects the source.

Outputs {#sec:outputs}
-------

Now that we have the sound we were dreaming of for our radio, we are ready to
export it to the world. We present here the various ways our stream can be
distributed, as well as the various ways it can be encoded.

### Soundcard output

The first basic output is the soundcard. As we have already seen many times, the
`output`\indexop{output} operator should select for us a decent soundcard output. You can also
use various output operators, depending on the library you want to use to
communicate with the soundcard `output.pulseaudio`, `output.alsa`,
`output.portaudio` and `output.ao`. The first two are generally a good choice.

### Dummy output

Liquidsoap also features an output called `output.dummy`\indexop{output.dummy} which allows streaming
to... nowhere! It can still be useful to animate source: without an output a
source does not produce a stream. As an illustration, suppose that we want to
log the metadata (say, the title and artist) of a stream without listening to
it. This could be performed as follows:

```{.liquidsoap include="liq/output.dummy.liq" from=header}
```

The source `s` is here a distant stream fetched by `input.http`. Whenever we see
a new track on `s`, we log the metadata in some file. The important part here is
the last line: the use of `output.dummy` will make the source regularly produce
a stream (as if it was connected to a soundcard output for instance) and we will
thus be able to inspect tracks. If there is no output it is connected to, no one
will ever ask `s` for data, and we would never see a track.

In fact, a script without any output will never do anything sensible with
respect to streams, and for this reason Liquidsoap will simply refuse to start
when there is no output, displaying the message

```
No output defined, nothing to do.
```

### Icecast

Icecast\index{Icecast} is a server on which Liquidsoap can send a stream, which will take care
of redistributing to the world. In order to use this method, you first need to
setup such a server, which will not be detailed here: you can refer to [the
introductory material](#sec:icecast-setup) or the [official
documentation](http://www.icecast.org) for this. We simply suppose here that we
have setup a sever on the local machine (its address will be `localhost`) with
the default password `hackme` (that you should really change if you do
not want to run into problems).

Streaming our radio to the world is then as simple as this:

```{.liquidsoap include="liq/output.icecast.liq" from=header}
```

The `output.icecast`\indexop{output.icecast} operator takes as first argument the encoding format:
`%mp3` means that we want to encode our stream in mp3. The encoding formats are
detailed in [next section](#sec:encoders), for instance `%mp3.abr(bitrate=160)`
would specify encoding in mp3 with average bitrate of 160 kbps, or
`%fdkaac(bitrate=64)` would specify encoding in aac format with bitrate of
64 kbps. Other arguments of `output.icecast` are: the host where Icecast is
located, the port of the Icecast server (`8000` is the default port), the
password to connect to the Icecast server, the mountpoint (this is the name of
the radio for Icecast) and finally the source we want to encode (here, we
suppose that our stream is named `radio`). We can then listen to the stream by
connecting to the url

  `http://localhost:8000/my-radio.mp3`

The url consists of the name of the Icecast server and its port, followed by the
mountpoint. This allows streaming multiple radios in a same server, by giving
them different mountpoint names. For instance, if we have a `rock` and a
`techno` stream, we can encode both of them, and encode each of them both in mp3
and aac with

```{.liquidsoap include="liq/output.icecast3.liq" from=header}
```

Here, first define a function `out` which acts as `output.icecast`, where the
common parameters have been specified in order not to have to repeat them for
each output, and then we define the various outputs. Note that it is absolutely
not a problem that a given source is encoded multiple times (excepting perhaps
that it requires some cpu resources).

Various arguments of `output.icecast` are available to provide more information
about your radio including its `name`, `genre` and provide a `description` of
it. The argument `dumpfile` can be useful to store the stream which is sent, in
order to keep it for later inspection, although we would advise setting up a
proper file output as described below.

#### Casting without ice

\index{harbor}

If you want to quickly test Icecast output without going through the hassle of
setting up an Icecast server, you can use the `output.harbor`\indexop{output.harbor} operator which
will use Liquidsoap's internal webserver _harbor_. It will make Liquidsoap start
a server which behaves like Icecast would, and it is as simple as this:

```{.liquidsoap include="liq/output.harbor.liq" from=header}
```

As you can remark, for `output.harbor`, you only need to specify the encoding
format, the mountpoint and the source to encode, and it will be available at

  `http://localhost:8000/my-radio.mp3`
  
for you to listen. You can protect the stream by passing an authentication
function in the `auth` argument: it receives the `login` and the `password`
which the listener provided, together with their `address`, and returns whether
access should be granted. For instance, in order to only let Bob in:

```{.liquidsoap include="liq/output.harbor2.liq" from=header}
```

Since this is an ordinary function, we can put whatever we want in it. The
following one logs every attempt and grants access to the listeners whose
password has odd length:

```{.liquidsoap include="liq/output.harbor3.liq" from=header}
```

The methods `on_connect` and `on_disconnect` are also useful to monitor
connections from listeners: the function they register receives a record
describing the listener, with its `ip` address, and on disconnection, the
`duration` of its session and the number of `bytes_sent` to it. The `listeners`
method returns the list of listeners currently connected.

#### Being the Icecast server {#sec:icecast-server}

With `output.harbor` we decide, in the script, which stream lives at which
mountpoint. Your DJs, your automation system and your other Liquidsoap
instances would rather decide that for themselves, as they do with a real
Icecast server. Liquidsoap can be that server, with the
`icecast.server`\indexop{icecast.server} operator:

```{.liquidsoap include="liq/icecast.server.liq" from=header}
```

The server is described by a single record, its _parameters_. Every field is
optional and takes a default value when it is missing, so that a server needs
little more than a password for the sources. That single line starts a server on
port 8000. Source clients connect on any mountpoint with the user `source` and
the password `hackme`, and listeners connect to those mountpoints. Since
`hackme` is also the default password, which everybody knows, Liquidsoap logs a
warning about it: a real server should use another one. A source
client connecting on `/my-radio.mp3` becomes available to listeners at
`http://localhost:8000/my-radio.mp3`, and we did not have to declare the
mountpoint anywhere. The server also serves a status page at `/`, the same
information as JSON at `/status.json`, and the JSON that Icecast provides at
`/status-json.xsl`, which players and website widgets read. Setting
`status_page = false` in the parameters turns these pages off, and the
`status_html` and `status_json` fields let you write your own pages from the
statistics of the server, which give for each mountpoint its name, its
listeners, its current metadata and its history.

The `icecast.server` operator relays the streams to the listeners. Use
`input.harbor` when the script itself should play the incoming stream.

**Mountpoints.** Most radios have more than one mountpoint: the live show, an
automated backup, a members-only stream, a low-bitrate version, and each of
those needs its own credentials, limits or fallback. All of this is given by a
single function, the `mount` field of the parameters, which the server calls
with the path of a mountpoint and which returns the parameters of that
mountpoint, or `null` when it has none of its own:

```{.liquidsoap include="liq/icecast.server-mounts.liq" from=header}
```

Here, the DJ streaming on `/live.mp3` logs in with their own credentials, at
most 100 listeners are accepted, and when the DJ disconnects, the listeners are
switched to the `/autodj.mp3` mountpoint without noticing it: their connection
stays the same and they come back to the live show as soon as it returns. The
test mountpoints are hidden from the status pages and disconnect their listeners
after ten minutes. Since `mount` is an ordinary function, wildcards, defaults
shared by several mountpoints, or a lookup in a table of our own are just code.

**Feeding a mountpoint from the script.** The `/autodj.mp3` mountpoint above
does not need an external source client: our script can feed it with one of its
own sources, so that the automated programming is served next to the live
mountpoints. The `attach_source` method of the server does this, from a source
of encoded content (see [there](#sec:encoded-streams)):

```{.liquidsoap include="liq/icecast.server-attach.liq" from=header}
```

The `format` argument is the encoder which writes the content for the listeners,
here a simple copy of the MP3 data, and `headers` are the headers describing the
stream that a source client would have sent.

**Deciding on listeners.** Paid streams, members areas or geo-restricted
contents all require deciding, for each listener, whether they should be let in
before the stream starts. This is the role of the `listener_decision` field of a
mountpoint, a function which receives the request of the listener and returns
what to do with it: refusing or redirecting it, limiting the duration of its
session, or sending it a short file, such as a jingle or an ad, before the
stream. The standard library provides ready-made decisions, which
`icecast.server.decision.all` combines, the first refusal winning:

```{.liquidsoap include="liq/icecast.server-decisions.liq" from=header}
```

Here, listeners of `/members.mp3` are refused when their address is in a list of
banned ones, when they do not provide a login and password from an `htpasswd`
file, or before 6 pm. The file follows the format of Icecast, with one
`user:hash` line per listener, where the hash is the MD5 digest of the password:
other kinds of hashes, such as those written by default by the `htpasswd` program
of Apache, are refused. If you already have a web service authenticating your
listeners for Icecast, `icecast.server.decision.url_auth` asks it with the same
protocol as Icecast does, so that it can be kept as it is.

**Following the listeners.** Listener statistics, royalty reports and dashboards
all rely on knowing who connects and when. The server reports those events to
the functions we register with its methods `on_listener_connect`,
`on_listener_disconnect`, `on_source_connect`, `on_source_disconnect` and
`on_metadata`:

```{.liquidsoap include="liq/icecast.server-events.liq" from=header}
```

The record received by the listener handlers describes the listener, with the
mountpoint, the user agent, and when it leaves, the `duration` of its session
and the number of `bytes_sent`. Since the address of a listener is personal
data, it is hashed before any of those see it, which still allows counting
unique listeners: the `address_hash` field of the parameters changes how. The
`stats()` method gives the same information about all the mountpoints at once.

**Logs and administration.** Log analyzers and statistics tools read the files
that Icecast writes, and `icecast.server` can write the same access, playlist
and error logs. When an `admin_password` is given, the server also serves
administration pages, under `/admin/`, where we can watch each mountpoint and
its listeners, update the metadata of a mountpoint or disconnect its source:

```{.liquidsoap include="liq/icecast.server-logs.liq" from=header}
```

Log files are usually rotated by a tool such as `logrotate`, which moves them and
then sends the `SIGHUP` signal to the program in order to have it open them
again. The function `on_signal`\indexop{on\_signal} registers a function to be
called when the process receives a signal, and here we use it to call the
`reopen_logs` method of the server.

**Moving from Icecast.** If you are already running an Icecast server, you do
not have to translate its configuration by hand:
`icecast.server.config.load` reads an Icecast XML configuration file and returns
the corresponding parameters. Moreover, a running server usually has sources and
listeners connected, and restarting it in order to change a password or a
fallback would disconnect all of them. The `reload` method instead replaces the
parameters of the running server, without disconnecting anyone. The new
parameters are checked first, and an error is raised, leaving the server as it
was, if they are invalid. We can thus reload the configuration file each time we
receive the `SIGHUP` signal, as Icecast does:

```{.liquidsoap include="liq/icecast.server-reload.liq" from=header}
```

Note that the parameters are computed by a function, which is called both when
the server starts and when it is reloaded. In this way, any change we make to
the parameters read from the file, such as
`icecast.server.config.load(config).{max_clients = 500}`, is applied again
at each reload.

### HLS output {#sec:HLS-output}

In the last few years, people have started moving away from Icecast and turn to
HLS\index{HLS} to distribute streams. Basically, a stream in HLS is a playlist of very
short portions of the stream, called segments, whose duration is generally
between 2 and 10 seconds. The playlist itself contains the last minute or so of
the stream, split in segments, and is regularly updated. Compared to Icecast,
this has the advantage of not requiring a constant connection from the user, and
is thus robust to network changes or disconnections, and moreover, the segments
are regular files and can thus be cached using the standard techniques for
serving files over http. Another useful feature of HLS is that multiple
encodings of the same stream can be served simultaneously: typically, one would
serve both a low and a high quality version of the stream, and the user can
seamlessly switch between the two depending on the quality of its connection
(e.g. when going from 3G to 5G on a phone).

The `output.file.hls` operator takes care of this. It takes as mandatory arguments
the directory where all the files will be put (the playlist and the segments), a
list of pairs of stream names and encoding formats (remember that a stream can
be encoded in multiple formats at once), and the source to encode. For instance,
if  we have a stream named `radio`, the script

```{.liquidsoap include="liq/output.file.hls.liq" from=header}
```

will generate an HLS stream in the directory `/tmp/hls`, by encoding the source
in two qualities (`mp3-low` which is mp3 encoded at the bitrate 96 kbps and
`mp3-hi` which is mp3 encoded at 160 kbps). The directory `/tmp/hls` would then
typically be served by an http server. If you have a look at the contents of
this directory, you will see that it contains

- a file `stream.m3u8`: this is the main playlist that your listeners should
  listen to (it links to streams in both qualities, between which the listener
  is able to choose),
- files `mp3-low.m3u8` and `mp3-hi.m3u8`: these are the playlists respectively
  corresponding to the stream in low and high quality,
- files `mp3-low_XX.mp3` and `mp3-hi_XX.mp3`, where `XX` are numbers: these are
  the encoded segments, which are created and removed as the stream goes by.
  
Some useful arguments of the `output.file.hls` operator are the following.

- `persist_at`: this specifies a file name which stores the state of the output
  (such as the currently created segments, in JSON format) and will be used to
  properly continue the HLS playlist in the case the script is stopped and
  restarted.
- `playlist`: the name of the main playlist, which is `"stream.m3u8"` by
  default.
- `segment_duration`: the duration of each segment, 10 seconds by default. For
  streams with video, it also depends on the encoder, see [there](#sec:hls-video).
- `segment_name`: specify a function to generate the name of the segment files.
- `segments`: the number of segments per playlist, 10 by default.
- `segments_overhead`: the number of segments to keep, which are not anymore in
  the playlist, 5 by default. It might happen that some listeners take some time
  to download the files, and that they have an "old" version of the playlist,
  which will contain names for "old" segments. It is thus important to keep a
  few old segments in order to accommodate for such situations.
- `reopen_on_error`: a function called when writing a segment fails. It receives
  the error and returns the number of seconds after which the output should be
  reopened, or `null` to raise the error instead. It waits 2 seconds by default,
  which keeps the stream alive when the disk hiccups.

Each stream of the list can carry information of its own, by decorating its
encoder with methods: `bandwidth` (in bits per second) and `codecs` (following
RFC 6381) are advertised in the main playlist, `video_size` gives the dimensions
in pixels, `extname` sets the extension of the segment files, and `id3`,
`id3_version` and `replay_id3` decide whether metadata are written into the
segments of that stream. For instance, `("mp3-low", %mp3(bitrate=96).{id3 =
false})` describes a stream whose segments carry no metadata, which is worth
doing because some players stop when they see a metadata in an HLS segment.

The output also has an `on_file_change`\indexop{on\_file\_change} method, which
registers a function called whenever a file of the stream is created, updated or
deleted. Use `on_file_change` to upload the segments to a webserver when they
are created and remove them from the webserver when they are not in use anymore.
The function receives a record with two fields: `path`, the full path of the
file, and `state`, which is one of

- `"created"`: a new segment file has been created,
- `"updated"`: the playlist file has been updated,
- `"deleted"`: a segment file has been deleted (and could be removed from the
  server).

A simple example of such a function would be

```{.liquidsoap include="liq/output.file.hls-on_file_change.liq" from=header}
```

Here, we are only printing but, again, we would typically copy the files
somewhere. The `synchronous=false` argument means that our function runs outside
of the streaming thread, which matters here because uploading a file takes time,
as we have explained in [there](#sec:on-metadata).

When the files are served from another place than the main playlist, such as a
content delivery network, the `prefix` argument is put in front of every file
name in the playlists: the media playlists as well as the segments. The
playlists can also carry tags for the players and the ad servers, such as
`#EXT-X-CUE-OUT` which announces an advertisement break: the `insert_tag` method
of the output adds one in front of the next segment. Here, we register a telnet
command which announces a 30 seconds ad break:

```{.liquidsoap include="liq/output.file.hls-cdn.liq" from=header}
```

A more involved example, inspired of
[`srt2hls`](https://github.com/mbugeia/srt2hls), is

```{.liquidsoap include="liq/output.file.hls2.liq" from=header}
```

It encodes the stream in AAC format, in three different qualities, with
some custom parameters set up.

#### Encoders

The [HLS specification](https://tools.ietf.org/html/rfc8216) only defines a
few formats for the segments, and a player meeting anything else cannot play
it. Liquidsoap thus only accepts the encoders (see [below](#sec:encoders)) which
produce one of them: `%mp3` and `%shine` for MP3 segments, `%fdkaac` for AAC,
and `%ffmpeg` with the `mpegts`, `mp4` (written as fragmented MP4), `adts`,
`mp3`, `ac3` or `eac3` formats. Any other one, such as `%wav` or `%ogg`, is
refused when the script starts. The `MPEG-TS` container (`format="mpegts"` with
`%ffmpeg`, as illustrated above) plays almost everywhere and suits most streams.

#### Serving with Liquidsoap

It is possible to have Liquidsoap directly serve the files for the HLS stream
with its internal web server with the operator `output.harbor.hls`. The
arguments of this operator are the same as those of `output.file.hls`, excepting
`port` and `path` which respectively specify the port of the server, and the
path where the stream is served, and `transport`, which can be set to
`http.transport.ssl(...)` in order to serve it over https. It is not recommended for listener-facing setup, because we do not
consider the internal web server harbor ready for heavy loads, but it can be
useful to sync up with a caching system such as CloudFront. A simple setup would
be

```{.liquidsoap include="liq/output.harbor.hls.liq" from=header}
```

which would make the stream of the `radio` source available at the url

  `http://localhost:8000/radio/stream.m3u8`

### File output

The next output we are going to see is the file output which, as you would
expect, is performed by the operator
`output.file`\indexop{output.file}\index{file!output}. It takes three arguments:
the encoding format, the name of the file, and the source we want to encode in
the file. For instance, we can encode a source `s` in the mp3 file `out.mp3`
with

```{.liquidsoap include="liq/output.file.liq" from=header}
```

The name of the file can be a string getter, which will dynamically generate the
filename. This is particularly useful in conjunction with
`time.string`\indexop{time.string} in order to generate a name based on current
time, for instance when archiving a radio stream as in the following example:

```{.liquidsoap include="liq/output.file2.liq" from=header}
```

The parameters `reopen_when` and `reopen_on_metadata` are particularly useful in
association to this mechanism in order to generate multiple files. The parameter
`reopen_when` allows to regenerate a new file (with an updated filename) when a
predicate is true. For instance, we can generate an archive per hour with:

```{.liquidsoap include="liq/output.file3.liq" from=header}
```

Here, the predicate `{0m}` given for the `reopen_when` argument is true whenever
the current minute is 0, i.e. at the beginning of every hour: we will thus
change file at the beginning of every hour. Whenever a new file is
created, the file name is computed again and will thus be labeled according to
current time. Also note that the directory depends on current time: Liquidsoap
will take care of creating the required directories for us. Reopening of the
file can also be performed by calling the `reopen` method of the output, so
that the above example could also be rewritten by regularly launching a thread
as follows:

```{.liquidsoap include="liq/output.file3b.liq" from=header}
```

A similar mechanism can be used to change the file name according to
metadata. In the following example, the name of the file is stored in a
reference. We then use the `reopen_on_metadata` argument to register a handler
on the stream which, when there is new metadata, updates the filename
accordingly and returns `true`, which instructs to reopen the file. It will thus
create a new file for each track, whose name is determined by the metadata.

```{.liquidsoap include="liq/output.file4.liq" from=header}
```

The argument `on_close` can be used to specify a function which is called
whenever we have finished writing to a file: this function takes the filename as
argument. This is particularly useful to upload archive files to a backup
server. For instance, in the script

```{.liquidsoap include="liq/output.file5.liq" from=header}
```

the function `on_file` is called each time an archive file is created. Here, we
call a command to simply copy this file to the `/radio/backup` directory, but a
more realistic application would for instance upload it on an ftp server or so.
The function `on_error` is there because an error raised inside `on_close`,
when the backup directory cannot be written for instance, stops the script.
The `reopen_on_error` argument receives the error and returns the number of
seconds after which the output should be reopened, 10 here, so that the radio
stays on the air and the logs tell us what went wrong. Returning `null`
raises the error and stops the script.

Some other useful optional arguments of the `output.file` operator are

- `append`: when set to `true`, the file will not be overwritten if it exists,
  but new data will be added at the end instead,
- `fallible`: when set to `true` the operator will accept fallible sources, it
  will start recording the source when it is available and stop when this is not
  the case anymore,
- `reopen_delay`: the minimum time, in seconds, between two reopenings
  triggered by `reopen_when` (120 by default).

The output also has `on_start` and `on_stop` methods, which register functions
called whenever
the output starts or stops:

```{.liquidsoap include="liq/output.file-on_stop.liq" from=header}
```

Both methods take a `synchronous` argument, which we have to give a value: with
`synchronous=true` the function runs in the streaming thread, and with
`synchronous=false` it runs in a thread of its own, as explained in
[there](#sec:on-metadata). An `on_stop` function is particularly useful when
`fallible` is set to `true`, since it is then called when the source fails, see
[there](#sec:offline-processing) for a concrete application.

### YouTube

Another way to stream your radio to the world consists in using the usual video
streaming platforms to deliver the contents. Let us illustrate this by sending
our `radio` stream to YouTube\index{YouTube} (the setup for streaming to other platforms such
as Twitch or Facebook live should more or less be the same). This is done as
follows:

```{.liquidsoap include="liq/youtube-output.liq" from=header}
```

The first thing we need to do here is to generate a video stream. Fancy ways to
achieve this are detailed in [this chapter](#chap:video). Here, we simply take
an image `image.jpg`, generate a video stream `v` from it and add it to the
`radio` stream using the `source.mux.video` operator. Note that if you wanted to
stream a video `video.mp4` instead of a static image, you could simply replace
the second line by\indexop{output.url}

```{.liquidsoap include="liq/youtube-output-video.liq" from=header to=footer}
```

as expected. Now that our `radio` stream has both audio and video, we need to
send it to YouTube. In order to do so, you first need to obtain the _stream key_
from [YouTube studio](https://studio.youtube.com/): this is the secret key which
will allow us to send our stream. Since we do not like to put secrets in
Liquidsoap scripts, we suppose that it is stored in the file `youtube-key` and
read it in the variable `ykey`: the function `file.contents` returns the
contents of the file and the `string.trim` function removes extraneous spaces or
newlines that you might have put around the key. Finally, we specify in `enc`
the way we want to encode video. Here, we use the FFmpeg encoder `%ffmpeg` which
is further described in [there](#sec:ffmpeg-encoder), and encode the video in
H.264 using the `libx264` encoder and the audio in mp3 using the `libmp3lame`
encoder. These settings should get you started on most setups, however they
require fine-tuning in order to improve quality, following explanations of
[there](#sec:encoders) and [there](#chap:video). In particular, the video
bitrate given by `b="300k"` is very low in order to make sure that it will be
working on any internet connection: if you have a fast one we suggest that you
increase this to something like `2000k` in order to have decent video
quality. Finally, we store in `rtmp_url` the address where we should stream (for
YouTube, this is `rtmp://a.rtmp.youtube.com/live2/` followed by the key) and use
the `output.url` operator to send our stream `radio` encoded with the encoder
`enc` to the url.

### SRT

In order to send a stream to another machine, be it on a local network or
across the internet, we recommend the use of the SRT\index{SRT} protocol, using
the `output.srt`\indexop{output.srt} operator, which has a low latency and was
designed to cope with network problems such as lost packets. This operator has two modes, which are specified by the
`mode` argument.

- In `"caller"` mode, which is the default one, it initiates a connection to a
  remote server (specified by the parameters `host` and `port`). For instance,

  ```{.liquidsoap include="liq/output.srt.liq" from=header}
  ```
  
  will connect to an SRT server on `localhost` on the default port `8000` (this
  client would typically be another instance of Liquidsoap with an `input.srt`
  input in `"listener"` mode) and stream the source `s` in wav format.
- In `"listener"` mode, it waits for clients to connect to it to send them the
  stream. The `port` argument specifies the port it listens to. For instance,
  the script will send the stream of the source `s` encoded in mp3 when a client
  connects to it:

  ```{.liquidsoap include="liq/output.srt2.liq" from=header}
  ```
  
  The stream can then be played by another Liquidsoap script with an `input.srt`
  in `"caller"` mode, or with external tools such as `ffplay`:

  ```
  ffplay srt://localhost:8000
  ```

  Several clients can connect at the same time, and the `max_clients` argument
  limits their number (there is no limit by default).

## Encoding formats {#sec:encoders}

The encoding\index{encoder} formats are specified by expressions of the form
```
%encoder
```

or

```
%encoder(parameters...)
```

if we need to specify some parameters. For instance, the encoding format for
mp3, with default parameters, is

```
%mp3
```

and the format for mp3 at 192 kbps in joint stereo is

```
%mp3(bitrate=192, stereo_mode="joint_stereo")

```

This means that if we want to use this for a harbor output, we will write

```{.liquidsoap include="liq/output.harbor4.liq" from=header}
```

<!-- \TODO{we can add "" around parameter names when they contain dashes} -->

Liquidsoap has support for almost every common standard format. We explain here
the main ones and refer to the [online
documentation](https://www.liquidsoap.info/doc-dev/encoding_formats.html) for
further details.

### MP3

The mp3\index{MP3} format is perhaps the most widespread and well-supported compressed
audio format. It provides reasonable quality and reasonable compression, so that
it is often a good choice. There are three variants of the mp3 encoder depending
on the way you want to handle bitrate (the number of bits of data per second the
encoder will produce):

- `%mp3` or `%mp3.cbr`: constant bitrate encoding,
- `%mp3.vbr`: variable bitrate, quality-based, encoding,
- `%mp3.abr`: average bitrate based encoding,
- `%mp3.fxp` or `%shine`: constant bitrate fixed-point encoding.

The first one is predictable: it will always output the same amount of data. The
second one is more adaptative: it will produce much data when the stream is
"complex", and less when it is more "simple", which means that we get a stream
of better quality, but whose bitrate is less predictable. The third one is a
balance between the two: it will adapt to the complexity of the stream, but will
always output the same bitrate on the average. You should rarely have to use the
last one: it is a constant bitrate encoder, like `%mp3`, which does not use
floating point computations (`fxp` stands for fixed-point), and is thus more
suitable for devices without hardware support for floats, such as some low-end
embedded devices.

The parameters common to all variants are

- `stereo` is either `false` or `true`: encode in mono or stereo (default is
  `stereo`),
- `stereo_mode` is either `"stereo"` or `"joint_stereo"` or `"default"`: encode
  left and right channels separately or conjointly (default is `"joint_stereo"`),
- `samplerate` is an integer: number of samples per seconds in the encoded
  stream (default is `44100`),
- `internal_quality` is an integer between 0 and 9: controls the quality of the
  encoding, 0 being the highest quality and 9 being the worst (default is 2, the
  higher the quality the more cpu encoding takes),
- `id3v2` is either `false` or `true`: whether to add Id3v2 tags (i.e. metadata
  in our terminology) to the stream (default is `false`).

The parameters for `%mp3` are

- `bitrate`: the fixed bitrate in kilobits per second (kbps) of the encoded
  stream (common values are 128, 160 and 192 kbps, higher means better quality
  but also higher bandwidth).

The parameters for `%mp3.vbr` are

- `quality`: quality of encoded data from `0` (the highest quality) to `9` (the worst
  quality).

The parameters for `%mp3.abr` are

- `bitrate`: average bitrate (kbps),
- `min_bitrate`: minimun bitrate (kbps),
- `max_bitrate`: maximun bitrate (kbps),
- `hard_min`: when `true`, strictly enforce `min_bitrate`.

The parameters for `%mp3.fxp` are

- `channels`: the number of audio channels (typically 2 for stereo),
- `samplerate`: the desired samplerate (typically 44100),
- `bitrate`: the desired bitrate (in kbps, typically 128).

For instance, constant 128 kbps bitrate encoding is achieved with

```{.liquidsoap include="liq/encoder-mp3-1.liq" from=header to=footer}
```

Variable bitrate with quality 7 and samplerate of 22050 Hz is

```{.liquidsoap include="liq/encoder-mp3-2.liq" from=header to=footer}
```

Average bitrate with mean of 128 kbps, maximun bitrate 192 kbps and ID3v2 tags
is

```{.liquidsoap include="liq/encoder-mp3-3.liq" from=header to=footer}
```

<!--
Optionally, liquidsoap can insert a message within mp3 data. You can set its
value using the `msg` parameter.  Setting it to `""` disables this feature. This
is its default value.
-->

Fixed-point encoding in stereo at 44100 Hz at 128 kbps is

```{.liquidsoap include="liq/encoder-mp3-4.liq" from=header to=footer}
```

### Wav

wav\index{WAV} is a non-compressed format: this means that you do not lose anything, but
it takes quite some space to store audio. Not recommended for streaming, but
rather for archiving. The parameters are

- `channels`: the number of channels (`1` and `2` can also respectively be
  specified with `mono` and `stereo`),
- `duration`: duration in seconds to set in the wav header,
- `samplerate`: the number of samples per second,
- `samplesize`: the number of bits per sample (only the values 8, 16, 24 and 32
  are supported for now, 16 being the reasonable default),
- `header`: whether a header should be issued or not (the value `false` means no
  header, and can be used for exchanging raw PCM data).
  
For instance,

```{.liquidsoap include="liq/encoder-wav.liq" from="# header" to="# footer"}
```

Because Liquidsoap encodes a possibly infinite stream, there is no way to know
in advance the duration of encoded data. However, the wav header has to be
written first, and its length is thus set to the maximum possible value by
default. If you know the expected duration of the encoded data and you actually
care about the wav length header then you should use the `duration` parameter.

### Ogg {#sec:ogg}

Liquidsoap has native support for Ogg\index{Ogg} which is a _container_: it is a file
format which can contain multiple streams (typically, audio and/or video). The
syntax for encoding in ogg is `%ogg(...)`, where the `...` is a list of
streams. The currently supported encoders for the streams themselves are Opus,
Vorbis, Speex and FLAC for audio, and Theora for video. For instance, we can
encode an opus stream in an ogg container with the encoder

```{.liquidsoap include="liq/encoder-ogg-1.liq" from=header to=footer}
```

For convenience, it is possible to simply write

```{.liquidsoap include="liq/encoder-ogg-2.liq" from=header to=footer}
```

instead of `%ogg(%opus)`, and similarly for other encoders. All ogg encoders
have a `bytes_per_page` parameter, which can be used to try to limit ogg logical
pages size, in bytes: this is the minimal amount of data which has to be read
contiguously. For instance,

```{.liquidsoap include="liq/encoder-ogg-3.liq" from=header to=footer}
```

The usual value is between 4 kB and 8 kB.

#### Ogg/Opus

The Opus\index{Opus} codec is an open-source codec intended as a modern replacement of both
standard codecs (MP3, Vorbis) and highly compressed codecs (AAC, Speex). This is
the one you should use by default for sound encapsulated in ogg, unless you have
specific needs. It has the same or better quality than equivalent codecs and is
free (both as in beer and as in speech). The only drawback is that it is
slightly less supported on the user-end than MP3 and AAC, although it tends to
be less and less the case.

The encoder is named `%opus` and its parameters are

- `samplerate`: samples per second (must be one of `8000`, `12000`, `16000`,
  `24000` or `48000`, default is 48000),
- `channels`: number of audio channels (must be `1` or `2`, default is 2, you
  can also write `mono` or `stereo` instead of `channels=1` or `channels=2`
  respectively),
- `vbr` specifies whether we want variable bitrate or not: it can either be
  `"none"` (for constant bitrate), `"constrained"` (for variable bitrate with
  constraints such as average target bitrate, which is the default) or
  `"unconstrained"` (for unconstrained variable bitrate),
- `bitrate`: encoding bitrate, in kilobits per second (between 5 and 512, can
  also be `"auto"` to leave the decision to the encoder which is the default),
- `signal`: can either be `"music"` or `"voice"` to specify the kind of input
  (this will influence the parameters of the encoder, by default the encoder
  regularly automatically determines the kind of input),
- `complexity`: the computational complexity between 0 (the fastest encoding, the lowest
  quality) and 10 (the slowest encoding and highest quality), by default the one
  chosen by the Opus library,
- `frame_size`: encoding frame size, in milliseconds (must be one of `2.5`,
  `5.`, `10.`, `20.`, `40.` or `60.`), smaller frame sizes lower latency but
  degrade quality, default is 20,
- `application` specifies the target application: `"audio"` (general audio
  and music, the default), `"voip"` (transmit voice over the
  internet) or `"restricted_lowdelay"` (lower the encoding delay down to 5 ms),
- `max_bandwidth` specifies the bandwidth of the sound to encode: can be
  `"narrow_band"` (for 3--4000 Hz), `"medium_band"` (for 3--6000 Hz),
  `"wide_band"` (for 3--8000 Hz), `"super_wide_band"` (for 3--12000 Hz) or
  `"full_band"` (for 3--20000 Hz), this is automatically detected by default,
- `dtx`: when set to `true`, the bitrate is reduced during silence or background
  noise,
- `phase_inversion`: when set to `false`, disables the use of phase inversion
  for intensity stereo, improving the quality of mono downmixes, but slightly
  reducing normal stereo quality.

More information about the parameters can be found in the [opus
documentation](http://www.opus-codec.org/docs/). A typical encoder would be

```{.liquidsoap include="liq/encoder-opus.liq" from=header to=footer}
```

#### Ogg/Vorbis

Vorbis\index{Vorbis} is an audio codec which was developed as an open-source replacement for
mp3. It is now largely considered as superseded by opus. There are three
variants of the encoder:

- `%vorbis`: quality-based encoder,
- `%vorbis.abr`: encoder with variable bitrate,
- `%vorbis.cbr`: encoder with fixed constant bitrate.

The common parameters are

- `channels`: the number of audio channels (`mono` and `stereo` are also
  supported for 1 and 2 channels, the default is 2),
- `samplerate`: the number of samples per second (the default is 44100).

The parameters specific to `%vorbis` are

- `quality`: the quality of the stream between -0.2 (the lowest quality and smallest
  files) and 1 (the highest quality and largest files).
  <!-- The `aotuv` implementation of vorbis can even go down to -0.2. -->
  
The parameters specific to `%vorbis.abr` are

- `bitrate`: the target average bitrate (in kilobits per second),
- `min_bitrate` and `max_bitrate`: the minimal and maximal bitrates.

The parameters specific to `%vorbis.cbr` are

- `bitrate`: the target bitrate (in kilobits per second).

For instance, a variable bitrate encoding can be achieved with

```{.liquidsoap include="liq/encoder-vorbis-vbr.liq" from=header to=footer}
```

an average bitrate encoding with

```{.liquidsoap include="liq/encoder-vorbis-abr.liq" from=header to=footer}
```

and a constant bitrate encoding with

```{.liquidsoap include="liq/encoder-vorbis-cbr.liq" from=header to=footer}
```

#### Ogg/Speex

The Speex\index{Speex} codec is dedicated to encoding at low bitrates, targeting applications
such as the transmission of voice over the internet, where having uninterrupted
transmission of the stream, with low latency, is considered more important than
having high-quality sound. It is now considered as superseded by the opus codec.

The encoder is named `%speex` and its parameters are

- `samplerate`: the number of samples per second,
- `mono` / `stereo`: set the number of channels to 1 or 2,
- `abr`: encode with specified average bitrate,
- `quality`: use quality based encoding with specific value between 0 (the lowest
  quality) and 10 (the highest quality), default being 7,
- `vbr`: encode with variable bitrate,
- `mode` sets the bandwidth of the signal: either `"narrowband"` (8 kHz,
  default), `"wideband"` (16 kHz) or `"ultra-wideband"` (32 kHz),
- `complexity`: the computational complexity between 1 (the fastest encoding and lowest
  quality) and 10 (the slowest encoding and highest quality),
- `vad`: when set to `true` detects whether the audio being encoded is speech or
  silence/background noise,
- `dtx`: when set to `true` further reduce the bitrate during silence.

#### Ogg/FLAC

The last audio codec supported in the Ogg container is FLAC\index{FLAC}. Contrary to other
codecs, it is a _lossless_ one, which means that, after decoding, you get the
exact same signal you encoded. However, the signal is still compressed in the
sense that encoded sound takes less space than the raw data, as found for
instance in the wav format. By opposition, most other codecs are lossy: they
deliberately forget about some parts of the signal in order to achieve higher
compression rates.

The flac encoding format comes in two flavors:

- `%flac` is the native flac format, useful for file output but not for
  streaming purpose,
- `%ogg(%flac)` is the Ogg/[FLAC]{.smallcaps} format, which can be used to
  broadcast data with icecast.
  
Note that contrarily to most other codecs, the two are not exactly the same.

The parameters are

- `channels`: the number of audio channels (2 by default, `mono` and `stereo`
  can also be used instead of `channels=1` and `channels=2`),
- `samplerate`: the number of samples per second (44100 by default),
- `bits_per_sample`: the number of bits per sample, must be one of 8, 16, 24 or
  32, the default being 16,
- `compression`: the compression level between 0 (faster compression time, lower
  compression rates)) and 8 (slower compression time, higher compression rate),
  default being 5.
  
For instance,
  
```{.liquidsoap include="liq/encoder-flac.liq" from=header to=footer}
```

A typical compression achieves around 75% of the original size for a rock song
and 50% for a classical music song.

### AAC

The AAC\index{AAC} codec (AAC stands for _Advanced Audio Coding_) was designed to be a
better replacement for MP3: it achieves better quality at the same bitrates and
can decently encode the stream it low bitrates. Unlike opus, its main competitor,
patent license is required for distributing an AAC codec. However, it has better
hardware support, especially on low-end devices.

The encoder is called `%fdkaac` and its parameters are

- `channels`: the number of audio channels (2 by default),
- `samplerate`: the number of samples per second,
- `bitrate`: encode at given constant bitrate,
- `vbr`: encode in variable bitrate with given quality between 1 (lowest bitrate
  and quality) to 5 (highest bitrate and quality),
- `aot`: specifies the _audio object type_ (the kind of encoding for AAC data,
  which has influence on quality and delay): it can either be `"mpeg4_aac_lc"`,
  `"mpeg4_he_aac"`, `"mpeg4_he_aac_v2"` (the default), `"mpeg4_aac_ld"`,
  `"mpeg4_aac_eld"`, `"mpeg2_aac_lc"`, `"mpeg2_he_aac"` or `"mpeg2_he_aac_v2"`,
- `bandwidth`: encode with fixed given bandwidth (default is `"auto"`, which
  means that the encoder is free to determine the best one),
- `transmux`: sets the transport format, should be one of `"raw"`, `"adif"`,
  `"adts"` (the default), `"latm"`, `"latm_out_of_band"` or `"loas"`,
- `afterburner`: when set to `true` use _afterburner_ which should increase
  quality, but also encoding time,
- `sbr_mode`: when set to `true`, use _spectral band replication_, which should
  enhance audio quality at low bitrates.

More information about the meaning of those parameters can be found in the
[hydrogenaudio knowledge
base](http://wiki.hydrogenaud.io/index.php?title=Fraunhofer_FDK_AAC). For
instance,

```{.liquidsoap include="liq/encoder-fdkaac.liq" from=header to=footer}
```

### FFmpeg {#sec:ffmpeg-encoder}

The `%ffmpeg`\index{FFmpeg} encoder is a versatile meta-encoder that uses the
FFmpeg library to encode in a wide variety of formats, including the ones
presented above, but also many more. It is the encoder we reach for whenever the
dedicated ones do not fit, and it is the only encoder for video. The general
syntax is

```
%ffmpeg(format="<format>", ...)
```

where `<format>` is the container type and `...` is the list of streams we want
to encode. All [FFmpeg muxers](https://ffmpeg.org/ffmpeg-formats.html#Muxers)
should be supported as formats, the full list can also be obtained by running
`ffmpeg -formats`. The special value `none` is also supported as format, in
which case the encoder will try to find the best possible one.

Each stream can either be

- `%audio`: for encoding native audio (this is the one you generally want to
  use),
- `%audio.raw`: for encoding audio in FFmpeg's raw format,
- `%audio.copy`: for transmitting encoded audio (see below),
- `%video` / `%video.raw` / `%video.copy`: similar but for video (this will be
  developed in [a later section](#sec:ffmpeg-video)).

The `%audio` and `%audio.raw` streams all take as parameters

- `codec`: the name of the codec to encode the stream (all [FFmpeg
  codecs](https://ffmpeg.org/ffmpeg-codecs.html) should be supported here,
  you can run the command `ffmpeg -codecs` to have a full list),
- `channels`: the number of audio channels,
- `samplerate`: the number of samples per second,

as well as parameters specific to the codec (any option supported by FFmpeg can
be passed here). For `%audio.raw`, the number of channels and the samplerate,
when they are not given, are taken from the first frame of the stream: a mono
source stays mono unless we pass `channels=2`. If an option is not recognized,
it will raise an error during the instantiation of the encoder.

For instance, we can encode in AAC using the MPEG-TS muxer and the FDK AAC
encoder, at 22050 Hz with

```{.liquidsoap include="liq/encoder-ffmpeg-fdkaac.liq" from=header to=footer}
```

The profile `aac_he_v2` we use here stands for _high-efficiency_ version 2 and
is adapted for encoding at low bitrates. Here is a list of profiles you can use

- `aac_he_v2`: bitrates below 48 kbps,
- `aac_he`: bitrates between 48 kpbs and 128 kbps,
- `aac_low`: the default profile (_low complexity_), adapted for bitrates above
  128 kbps.
  
<!-- \TODO{also mention the "aac" encoder} -->

We can encode in AAC in variable bitrate with

```{.liquidsoap include="liq/encoder-ffmpeg-fdkaac-vbr.liq" from=header to=footer}
```

where `vbr` specifies the quality between 1 (the lowest quality and bitrate) and 5
(the highest quality and bitrate). We can encode mp3 at constant bitrate of 160 kbps
with

```{.liquidsoap include="liq/encoder-ffmpeg-mp3.liq" from=header to=footer}
```

We can encode mp3 in variable bitrate quality 4 with

```{.liquidsoap include="liq/encoder-ffmpeg-mp3-2.liq" from=header to=footer}
```

where quality ranges from 0 (the highest quality, 245 kbps average bitrate) to 9
(the lowest quality, 65 kbps average bitrate). We can encode mp3 in variable bitrate
with 160 kbps average bitrate with

```{.liquidsoap include="liq/encoder-ffmpeg-mp3-3.liq" from=header to=footer}
```

An encoding in Ogg/Opus with default parameters can be achieved with

```{.liquidsoap include="liq/encoder-ffmpeg-opus.liq" from=header to=footer}
```

Beware that the codec is `libopus` (not `opus` which is for standalone opus) and
that the default samplerate of 44100 is not supported in the Opus format (which
is why we force the use of 48000 instead).

Some encoding formats, such as wav, avi or mp4, require rewinding their stream
and write a header after the encoding of the current track is over. When
`output.file` writes to a regular file, the encoder can go back in it, so that
it can rewrite such headers once the encoding is over. Those formats can thus be
used for files, but not for streams, which cannot be rewound: they cannot be
sent to Icecast for instance.

### Encoded streams {#sec:encoded-streams}

\index{encoded stream}

By default, all the sources manipulate audio (or video) in Liquidsoap's internal
format, which is raw data: for audio, it consists in sequences of samples (which
are floats between -1 and 1). This is adapted to the manipulations of streams we
want to make, such as applying effects or switching between sources. Once we
have properly generated the stream, the outputs use encoders to convert this to
compressed formats (such as mp3) which take less space. We detail here a unique
feature of the FFmpeg encoder: the ability to directly manipulate encoded data
(such as audio encoded in mp3 format) within Liquidsoap, thus avoiding useless
decoding and re-encoding of streams in some situations. Note that most usual
operations (even changing the volume for instance) are not available on encoded
sources, but this is still quite useful in some situations, mainly in order to
encode multiple times in the same format.

Remember that we can encode audio in mp3 format using FFmpeg with the encoder

```{.liquidsoap include="liq/encoder-ffmpeg-mp3-lame.liq" from=header to=footer}
```

This says that we want to generate a file in the mp3 format, and that
we should put in audio which is encoded in mp3 with the LAME library. Now, if we
change this to

```{.liquidsoap include="liq/encoder-ffmpeg-mp3-copy.liq" from=header to=footer}
```

this says that we want to generate a file in the mp3 format, and that we should
put in directly the stream we receive, which is supposed to be already
encoded. The name `%audio.copy` thus means here that we are going to copy audio
data, without trying to understand what is in there or manipulate it in any way.

#### Streaming without re-encoding

As a first example, consider the following very simple radio setup:

```{.liquidsoap include="liq/no-decoding1.liq" from=header to=footer}
```

Our radio consists of a playlist, that we stream using Icecast in mp3. When
executing the script, Liquidsoap will decode the files of the playlist in its
internal format and then encode them in mp3 before sending them to Icecast.
However, if our files are already in mp3 we are doing useless work here: we are
decoding mp3 files and then encoding them in mp3 again to broadcast
them. Firstly, this decoding-reencoding degrades the audio quality. And
secondly, this is costly in terms of cpu cycles: if we have many streams or have
more involved data such as video, we would rather avoid that. This can be done
as explained above as follows:

```{.liquidsoap include="liq/no-decoding2.liq" from=header to=footer}
```

Here, since we use the FFmpeg encoder with `%audio.copy`, Liquidsoap knows that
we want `radio` to contain encoded data, and it will propagate this information
to the `playlist` operator, which will thus not try to decode the audio
files. The `output.icecast` operator guesses the MIME type of the stream from
the container of the `%ffmpeg` encoder, and its `format` argument can be used to
specify it by hand for the containers it does not know.

Again, this is mostly useful for relaying encoded data, but we loose much of the
Liquidsoap power, which does not know how to edit encoded data. For instance, if
we insert the line

```{.liquidsoap include="liq/bad/no-decoding3.liq" from=header to=footer}
```

in the middle, in order to change the volume of the `radio`, we will obtain the
error

```
Error 5: this value has type
  source(audio='A, _)
  where 'A is a track and a track of type: pcm, pcm_s16 or pcm_f32 (inferred at bad/no-decoding3.liq, line 4, char 8-27)
but it should be a subtype of
  source(audio=ffmpeg.copy(containers=mp3), _)
```

which says that `amplify` is only able to manipulate audio data in internal
format (`pcm`, `pcm_s16` or `pcm_f32`) whereas we have here encoded data
(`audio=ffmpeg.copy(...)`).

Now, suppose that, in addition to transmitting the mp3 files through Icecast, we
also want to provide another version of the stream in opus. In this, case we
need to decode the stream provided by the source, which is encoded in mp3,
before being able to convert it in opus. This can be achieved with
`ffmpeg.decode.audio`, which will decode any encoded stream into Liquidsoap
internal format, after which we can handle it as usual:

```{.liquidsoap include="liq/no-decoding4.liq" from=header to=footer}
```

Incidentally, the functions `ffmpeg.decode.video` and
`ffmpeg.decode.audio_video` are also provided to decode streams with video and
both audio and video respectively.

#### Encode once, output multiple times

It sometimes happens that we want to have the same source, encoded in the same
format, by multiple outputs. For instance, in the following script, we have a
`radio` source that we want to encode in mp3 and output in Icecast, in HLS and
in a file:

```{.liquidsoap include="liq/multiple-encoders.liq" from=header}
```

Because there are three outputs with `%mp3` format, Liquidsoap will encode the
stream three times in the same format, which is useless and can be costly if you
have many streams or, worse, video streams. We would thus like to encode in mp3 once,
and send the result to Icecast, HLS and the file.
<!--

The `%mp3` encoder does not support this, but fortunately the FFmpeg encoder
does. Recall that we can encode in mp3 using this encoder as follows:

```{.liquidsoap include="liq/multiple-encoders2.liq" from=header}
```

For now, we have not gained much: we are still encoding three times, using
`%ffmpeg` instead of `%mp3`.

We can then improve things by splitting the encoding in two parts:

- firstly, we are going to use `ffmpeg.encode.audio` with
  ```
  %ffmpeg(%audio(codec="libmp3lame"))
  ```
  in order to have our `radio` source stream mp3 instead of streaming audio in
  Liquidsoap's internal format,
- secondly, we are going to use for the outputs the encoder
  ```
  %ffmpeg(format="mp3", %audio.copy)
  ```
  where `%audio.copy` means that the encoder should simply pass on the audio
  data (which is already encoded in mp3 by the preceding point) instead of
  trying to encode by itself.

--> This can be achieved by using the `ffmpeg.encode.audio` operator which will
turn our source in Liquidsoap's internal format into one with encoded audio
(using FFmpeg). This encoded audio can then be passed to the various outputs
using the `%ffmpeg` encoder with `%audio.copy` to specify that we want to simply
pass on the encoded audio. Concretely, the following script will encode the
`radio` source once in mp3, and then broadcast it using Icecast, HLS and file
outputs:

```{.liquidsoap include="liq/multiple-encoders3.liq" from=header}
```

As expected, Liquidsoap also provides the
variants `ffmpeg.encode.video` and `ffmpeg.encode.audio_video` of the
`ffmpeg.encode.audio` function in order to encode video sources or sources with
both audio and video.

Note that the function `ffmpeg.decode.audio` can be thought of as an "inverse"
of the function `ffmpeg.encode.audio`: this means that the script

```{.liquidsoap include="liq/ffmpeg.encode-decode.liq" from=header}
```

will play the source `s`, after uselessly encoding it in mp3 and decoding it
back to Liquidsoap's internal format for sources.

One situation calls for encoding more often rather than less. All the listeners
of an `output.harbor` share a single encoder by default, so a listener which
connects receives a stream which started in the middle of the state of that
encoder. The argument `dedicated_encoder=true` gives each listener a fresh
encoder of its own. Each encoder costs what an encoder costs, so keep
`dedicated_encoder` for outputs with few listeners, or for `%ffmpeg` in copy
mode where nothing is encoded.

### External encoders

\index{external!encoder}

Although the `%ffmpeg` encoder does almost everything one could dream of, it is
sometimes desirable to use an external program in order to encode our audio
streams. In order to achieve this, the `%external` encoder can be used: with it,
an external program will be executed and given the audio data on the standard
input (as interleaved little-endian 16 bits integer samples), while we expect to
read the encoded data on the standard output of the program.

The parameters of the `%external` encoder are

- `process`: the name of the program to execute,
- `channels`: the number of audio channels (2 by default),
- `samplerate`: the number of samples per seconds (44100 by default),
- `header`: whether a wav header should be added to the audio data (`true` by
  default),
- `restart_on_metadata` or `restart_after_delay`: restart the encoding process
  on each new metadata or after some time (in seconds),
- `restart_on_crash`: whether to restart the encoding process if it crashed
  (this is useful when the external process fails to encode properly data after
  some time).

For instance, we can encode in mp3 format using the `lame` binary with the
encoder

```{.liquidsoap include="liq/encoder-external.liq" from=header to=footer}
```

Videos can also be encoded by external programs, by passing the flag
`video=true` to `%external`: in this case, the data is given in AVI format on
the standard input. For instance, a compressed Matroska file (with H.264 video
and mp3 audio) can be produced using the `ffmpeg` binary with

```{.liquidsoap include="liq/encoder-external2.liq" from=header to=footer}
```

Interacting with other programs {#sec:interaction}
-------------------------------

We now present the various ways offered by Liquidsoap in order to interact with
other programs.

### Sound from external sources

Let us first investigate the ways we provide in order to exchange audio data
with other programs.

#### JACK {#sec:JACK}

If the other program has support for it, the best way to exchange audio data is
to use the [_JACK library_](https://jackaudio.org/)\index{JACK}, which is dedicated to this
and provides very good performances and low latency. In order to use it, you
first need to run a JACK server: this is most easily done by using applications
such as _QjackCtl_ which provides a convenient graphical interface. Once this is
done, the applications using JACK export virtual ports which can be connected
together.

In Liquidsoap, you can use the operator `output.jack`\indexop{output.jack} to create a port to which
the contents of a source will be streamed, and `input.jack`\indexop{input.jack} to create a port
from which we should input a stream. When using this operators, it is a good
idea to set the `id` parameter, which will be used as the name of the
application owning the virtual ports.

For instance, in order to shape the sound of our radio, we might want to use
[_JAMin_](http://jamin.sourceforge.net/)\index{JAMin}, which is an audio mastering tool
providing a multiband equalizer, a multiband compressor, a limiter, a spectrum
analyzer and various other useful tools along with a graphical interface:

![](img/jamin.png)

In order to do so, our script might look like this:

```{.liquidsoap include="liq/jack.liq" from=header to=footer}
```

We generate a `radio` source (here, this is a simple playlist), and send it to
JACK using `output.jack`. Then we receive audio from JACK using `input.jack` and
output it to Icecast. Finally, using an external tool such as QjackCtl we need
to connect the output we created to JAMin, as well as the output of JAMin to our
script:

![](img/jack-ex.png)

#### External decoders/encoders {#sec:pipe}

If JACK is not available, a more basic way of interacting with external tools is
by the `pipe`\indexop{pipe} operator, which runs the program specified in the
`process` argument, writes audio to the standard input of the program and reads
the audio from the standard output of the program. Both input and output are
supposed to be encoded in wav format. For instance, instead of using the _Stereo
Tool_\index{Stereo Tool} library (as explained in [there](#sec:stereo-tool)),
you could also use the binary to process your sound as follows to perform
mastering:

```{.liquidsoap include="liq/stereotool.liq" from=header to=footer}
```

(where you should replace `/usr/bin/stereo_tool_cmd_64` by the actual path where
the Stereo Tool binary is located, `myradio.sts` by your configuration file, and
`seckey` by your actual license key).

By default, the `pipe` operator launches a new process on each new
track. However, this does not play well with Stereo Tool which needs to be run
continuously: this is why we set `replay_delay` to 1, which means that we want
to keep the same process across tracks and that metadata should be passed from
the input to the output source with a delay of 1 second (which is approximately
the delay introduced by the tool to process sound).

As another illustration, we can use the `ffmpeg` binary in order to amplify a
source `s` with

```{.liquidsoap include="liq/pipe-ffmpeg.liq" from=header to=footer}
```

Of course, in practice, using the builtin `amplify` operator is a much better
idea if you simply want to change the volume.

### Running external programs {#sec:run-external}

\index{external!program}
\index{process}

We also have the possibility of executing external programs for performing
various actions, by using the `process.run`\indexop{process.run} function. For instance, suppose that
we have a program `send-text-msg` to send a text message to the owner of the
radio. The script

```{.liquidsoap include="liq/blank.detect.liq" from=header to=footer}
```

uses the `blank.detect` operator, which calls a function when blank is detected
on a source, and runs this program in order to alert that the radio has a
problem.

The function `process.run` optionally takes an argument `timeout` which
specifies the maximum number of seconds the program can take (if this is
exceeded, the program is ended). It returns a record whose fields are as
follows:

- `status`: a string describing how the program ended. It can either be
  
  - `"exit"`: the program exited normally (this is the value usually
    returned),
  - `"stopped"`: the program was stopped (it has received a STOP signal),
  - `"killed"`: the program was killed (it has received a KILL signal),
  - `"exception"`: the program raised an exception,
  - `"timeout"`: the `timeout` we gave was reached and the program was ended.
  
  This field itself has two fields detailing the return value:
  
  - `code`: this is an integer containing the return code if the program exited,
    or the signal number if the program was stopped or killed,
  - `description`: a string containing details about the exception in the case
    the program raised one, or the run time in the case of a timeout.
    
- `stdout`: what the program wrote on the standard output,
- `stderr`: what the program wrote on the standard error.

In the vast majority of cases, the program will return `"exit"` as status, in
which case one should check whether the return code is 0 (the program ended
normally) or not (the program ended with an error, and the status generally
indicates the cause of an error leading to the end of the program, in a way
which depends on the program). One thus typically checks for the end of the
program in the following way:

```{.liquidsoap include="liq/process.run-check.liq" from=header}
```

For convenience, the function `process.test` essentially implements this and
returns whether the process exited correctly or not, which is convenient if you
do not need to retrieve the standard output or error:

```{.liquidsoap include="liq/process.test.liq" from=header}
```

The field `stdout` of the returned value contains what the program printed on
the standard output. For instance, in the script

```{.liquidsoap include="liq/process.run-stdout.liq" from=header}
```

we use `process.run` to execute the command

```
find ~/Music -type f | wc -l
```

which prints the number of files in the `~/Music` directory, we then read the
standard output, use `string.trim` to remove the newline printed after the
number, and then `int_of_string` to convert this value to an integer. Finally,
we print the number of files. For convenience, the command `process.read`
executes a command and returns its standard output, which is a bit shorter if we
assume that the program will exit normally:

```{.liquidsoap include="liq/process.read.liq" from=header}
```

Finally, the variant `process.read.lines` returns the list of all lines printed
by the process on the standard output. For instance, the command

```
find ~/Music -type f
```

will list all files in the `~/Music` directory. We can use this to play all
files in this directory as follows:

```{.liquidsoap include="liq/process.read.lines2.liq" from=header}
```

Here, `l` contains the list of all our files in the `~/Music` directory. We use
`list.shuffle` to put it in a random order, print its length (obtained with
`list.length`) and finally pass it to the `playlist.list` operator which will
play all the files.

#### Passing data to programs {#sec:shell-security}

Extra care should be taken when passing data from external users to programs.
This is typically the case if we use an external script in order to validate
credentials for `input.harbor`. By default, the command is run by a shell, so if
we simply inserted the login of the user in it, with
`"./harbor-auth #{login.user}"`, a user calling themselves `$(rm -rf ~)` would
have the shell run this command for us! Escaping the string with `string.quote`
is not enough either: it follows the conventions of JSON, not those of the
shell, which still interprets `$(...)` inside double quotes.

The safe way is to not use a shell at all. When we give the `args` argument to
`process.run`, or to one of its variants `process.read`, `process.read.lines`
and `process.test`, the first argument is the name of the program, and `args` is
the list of its arguments. The program receives each of them as it is, whatever
characters it contains:

```{.liquidsoap include="liq/input.harbor-auth2.liq" from=header to=footer}
```

Sometimes we do need a shell, for instance in order to pipe the output of a
program into another one. In this case, each value inserted in the command
should go through the function
`process.quote`\indexop{process.quote}\index{string!escaping}, which quotes it
for the shell:

```{.liquidsoap include="liq/process.quote.liq" from=header to=footer}
```

Following this practice should make your script pretty secure, but there is no
way to be 100% sure that a corner case was not missed. In order to further
improve security, Liquidsoap provides the possibility to
_sandbox_\index{sandbox} processes, which means running them in a special
environment which checks whether the directories the program reads from and
writes to are allowed ones, whether it is allowed to use the network, and so
on. In order to use this, one should set the `sandbox` configuration key as
follows:

```{.liquidsoap include="liq/sandbox.liq"}
```

When this is done, every execution of a program by `process.run` (or derived
functions) will be done using the sandboxing program `bwrap` (which can be
changed with the configuration key `sandbox.binary`). If `bwrap` is missing or
cannot create a sandbox, which is often the case inside a Docker container,
Liquidsoap refuses to start rather than run your programs without protection.
The following configuration keys can then be set in order to change the
permissions the run programs have by default:

- `sandbox.ro`: which directories the programs can read from (the root directory
  by default),
- `sandbox.rw`: which directories the programs can read from and write to (the
  home directory and the temporary directory by default),
- `sandbox.network`: whether programs have the right to use network (this it the
  case by default),
- `sandbox.shell`: whether programs have the right to run commands inside shell
  (this it the case by default).

The following arguments of the function `process.run`, can also be set for
changing these values for a particular program instead of using the default
settings as specified above:

- `rodirs`: which directories the program can read from (defaults to the value
  specified in `sandbox.ro` configuration key),
- `rwdirs`: which directories the program can read from and write to (defaults
  to the value specified in `sandbox.rw` configuration key),
- `network`: whether program has the right to use network (defaults to the value
  specified in `sandbox.network` configuration key).

For instance, suppose that the program `harbor-auth` we are using to
authenticate harbor clients uses files in the directory `/users`. We can ensure
that it only reads from there with

```{.liquidsoap include="liq/input.harbor-auth3.liq" from=header to=footer}
```

In this way, even if a malicious user manages to use our authentication script
to take control of our machine, he will not be able to access more than the list
of users.

### JSON {#sec:json}

In order to exchange data with other programs (via `process.run`, files, and so
on), the preferred way for formatting data is _JSON_\index{JSON}, which is a
standard way of representing structured data (consisting of records, arrays,
etc.) and is supported by most modern languages.

#### Converting to JSON

You can obtain the JSON representation of any Liquidsoap value with the function
`json.stringify`, which takes a value as argument and returns its JSON
representation. For instance, here is the way some Liquidsoap values are
converted to JSON:

Liquidsoap `()` `true` `"abc"` `23` `2.4`
---------- ---- ------ ------- ---- -----
JSON       `[]` `true` `"abc"` `23` `2.4`

Liquidsoap `[2, 3, 4]` `(12, 1.2)`
---------- ----------- -----------
JSON       `[2, 3, 4]` `[12, 1.2]`

Liquidsoap  `[("f", 1), ("b", 4)]`  `{x=1, y="a"}`
----------  ----------------------  --------------------
JSON        `[["f", 1], ["b", 4]]`  `{"x": 1, "y": "a"}`

The default output of `json.stringify` is designed to be pleasant to read for
humans. If you want to have a small representation (without useless spaces and
newlines), you can pass the argument `compact=true` to the
function.

<!--
Alternatively, one can also use the syntax

```liquidsoap
let json.stringify j = data
```

to convert `data` as a JSON string and store it in variable `j`. This syntax
moreover allows parsing an associative list as a JSON object (instead of a list
of pairs) by specifying the type together with the annotation "`as object`". For
instance,

```{.liquidsoap include="liq/json.stringify-as-object.liq" from=header to=footer}
```

will store the JSON object

```
{"f": 1, "b": 4}
```

into `j` instead of the associative list shown above.
-->

We can also build a JSON object field by field, with the function
`json.object()`\indexop{json.object}, whose `add` method adds a field and whose
`remove` method removes one. For instance,

```{.liquidsoap include="liq/json.liq" from=header}
```

will print

```
{ "artist": "myself", "title": "my song" }
```

#### Parsing JSON data

Conversely, JSON values can be converted to Liquidsoap using the syntax

```{.liquidsoap include="liq/json.parse-syntax.liq" from=header to=footer}
```

which parses the string `json` as JSON data and assigns the result to `x`: this
resulting value will be a record whose fields correspond to the JSON data.

For instance, suppose that we have a script `next-song-json` which returns, in
JSON format, the next song to be played along with cue in and out points and
fade in and out durations. A typical output of the script would be of the form

```
{
  "file": "test.mp3",
  "cue_in": 1.1,
  "cue_out": 239.0,
  "fade_in": 2.5,
  "fade_out": 3.2
}
```

The following script uses `request.dynamic` which will call a function
`next_song` in order to get the next song to be played. This function

- uses `process.read` to obtain the output of the external script
  `next-song-json`,
- uses `let json.parse` to parse this JSON as a record (whose fields will be
  `file`, `cue_in`, `cue_out`, `fade_in` and `fade_out`),
- extracts the parameters of the song from the returned record,
- returns a request from the song annotated with cue and fade parameters.

The cue and fade parameters are then applied automatically: `liq_cue_in` and
`liq_cue_out` are processed during request resolution, while `liq_fade_in` and
`liq_fade_out` are read by `fade.in` and `fade.out`, because we pass them
`allow_metadata_override=true`{.liquidsoap}, and applied to every track because
we pass them `track_sensitive=true`{.liquidsoap}.

```{.liquidsoap include="liq/json-fade-cue.liq" from=header}
```

#### YAML, XML and sqlite

Configuration files are often written in YAML\index{YAML} rather than in JSON.
The construction `let yaml.parse`, which we have met in [the language
chapter](#chap:language), reads one exactly as `let json.parse` reads JSON:

```{.liquidsoap include="liq/yaml.liq" from=header to=footer}
```

The function `yaml.stringify` converts a value back into YAML. Liquidsoap
implements a subset of the YAML specification, which covers what a configuration
file needs and leaves out the more exotic constructions.

Playlists and podcast feeds come in XML\index{XML}, which `let xml.parse` reads
in the same way. Both YAML and XML are always available, so you do not need to
check how Liquidsoap was compiled before using them.

Finally, a radio which keeps a history of what it played, or a list of the
requests of its listeners, is better served by a database than by a file.
Liquidsoap talks to sqlite\index{sqlite} through the `sqlite`\indexop{sqlite}
function, which opens a database file and returns an object with methods such
as `exec`, `query`, `insert`, `select` and `iter`.

### Watching files

\index{file!watch}

A simple, although not very robust, way of communicating data with external
programs is through files. For instance, suppose that we have a webserver on
which users can make requests. When this is the case, our server writes the name
of the file to play in a file `to-play`. In the following script, whenever the
file `to-play` is modified, we push it in a queue so that it is played online,
and we play the `default` source if there is no request:\indexop{request.queue}

```{.liquidsoap include="liq/file.watch.liq" from=header to=footer}
```

In order to do so, we use the `file.watch` function, which registers a function
to be called whenever a file changes: here, when the file `to-play` is modified, the
function `on_request` is called, which reads the contents of the file and pushes
a corresponding request on the queue. Of course, we could easily combine this
with the techniques of previous paragraph and store the file in JSON format to
add additional information about the request.

If at some point you do not need to watch the file for changes anymore, the
(unit) value returned by `file.watch` has a method `unwatch` which can be called
to stop calling the function when the file is modified. For instance,

```{.liquidsoap include="liq/file.watch-unwatch.liq" from=header}
```

As another example, we could store the volume to be applied to our `radio`
stream in a file named `volume` as follows:

```{.liquidsoap include="liq/file.watch-volume.liq" from=header to=footer}
```

although this is more easily achieved using the `file.getter.float` function, as
explained in [an earlier section](#sec:amplification).

### The telnet server {#sec:telnet}

\index{telnet}
\index{server}

A common way of interacting between Liquidsoap and another program is through
the telnet server, which can be used to by external programs to run commands in
the scripts.

#### Configuration

In order to start the server, one should begin by calling the `server.telnet`
function:

```{.liquidsoap include="liq/server.telnet.liq" from=header}
```

Related configuration keys can be set:

- `settings.server.telnet.bind_addr`: the IPs from which the telnet server
  accepts commands (`"127.0.0.1"` by default, which means that only the local
  host can connect to the server, for security reasons: the telnet server asks
  for no password, see [there](#sec:security)),
- `settings.server.telnet.port`: the port on which the server is listening
  (`1234` by default),
- `settings.server.timeout`: timeout for read and write operations (30 seconds
  by default), if nothing happens for this duration the client is disconnected
  (setting this to a negative value disables timeout).
  
#### A running example

In order to illustrate the use of the telnet server we will be considering the
following simple script, which implements a simple radio:

```{.liquidsoap include="liq/telnet-radio.liq" from=header to=footer}
```

You can see that we have enabled telnet support and that our radio consists of a
request queue named `reqs` with a fallback on a playlist named `main`.

#### Executing commands

We can connect to the server using the `telnet` program with

```
telnet localhost 1234
```

Here, `localhost` means that we want to connect on the local machine and `1234`
is the default port for the server. Once this is done, we can begin typing
commands and the server will answer to us. For instance, we can know the list of
available commands by typing

```
help
```

to which the server will answer with

```
Available commands:
|- exit
|- help [<command>]
|- main.next
|- main.reload
|- main.skip
|- main.uri [<uri>]
|- quit
|- reqs.flush_and_skip
|- reqs.push <uri>
|- reqs.queue
|- reqs.remove <rid>
|- reqs.skip
|- request.all
|- request.metadata <rid>
|- request.resolving
|- request.trace <rid>
|- runtime.memory
|- shutdown
|- uptime
|- var.get
|- var.list
|- var.set <name> = <value>
`- version

Type "help <command>" for more information.
END
```

(we have left out of this list the commands specific to the output and to the
garbage collector)

The answer to a command can be arbitrary text, but always ends with a line
containing only `END`, which is convenient when automating communications
through telnet.

We have already seen that commands can also be sent with shell one-liners such
as

```
echo reqs.skip | telnet localhost 1234
```

which will launch the `reqs.skip` command on the telnet server.

If you like web interfaces more than old shell programs, you can add\indexop{server.harbor}\index{harbor}

```{.liquidsoap include="liq/server.harbor.liq" from=header to=footer}
```

in your script, and the telnet server will be available on your browser at the
url

```
http://localhost:8000/telnet
```

(the port and the url can be configured by passing `port` and `uri` parameters
to the function `server.harbor`). If you point your browser at this page, you
should see a web emulation of the telnet server which looks like this:

![](img/server.harbor.png)

#### Generic commands

Let us present the generic commands listed above, in the answer to the `help`
command, i.e. the commands which will always be present in the telnet server of
a script:

- `exit` ends the telnet communication,
- `help` prints the list of available commands, or prints detailed help about a
  command if called with a command name as argument:
  
  ```
help version
Usage: version
  Display liquidsoap version.
END
  ```

  (the "usage" line explains how the command should be used, and which arguments
  are expected),
  
- `quit` is the same as `exit`,
- `shutdown` stops the script,
- `uptime` shows for how long the script has been running,
- `version` displays the Liquidsoap version,
- `runtime.memory` prints how much memory the process uses.

Some commands can be used to inspect the requests manipulated by
Liquidsoap. Those are identified by their _request identifier_, or _rid_, which
is a number uniquely identifying the request.

- `request.all` lists all the requests used up to now,
- `request.metadata` can be used to list the metadata associated to a particular request,
- `request.resolving` lists all the requests which are being resolved, such as
  distant files being downloaded,
- `request.trace` shows the log associated to a particular request, which can be
  useful to know information about it, such as the reason why it failed to
  be resolved.

In a typical telnet session, we could ask for the known requests:

```
request.all
12 11 10 9
END
```

ask for the metadata of a particular request:

```
request.metadata 12
status="ready"
filename="/path/to/file.mp3"
temporary="false"
initial_uri="/path/to/file.mp3"
rid="12"
artist="The artist"
title="My song"
END
```

The first five lines are added by Liquidsoap and the following ones come from
the file. The `status` is one of `"idle"`, `"resolving"`, `"ready"`,
`"destroyed"` and `"failed"`. We can also trace a valid request:

```
request.trace 12
[2021/05/20 17:04:06] Pushed ["/path/to/file.mp3";...].
[2021/05/20 17:04:06] Currently on air.
END
```

push an invalid request and trace it:

```
reqs.push non-existent-file
13
END
request.trace 13
[2021/05/20 17:05:16] Pushed ["non-existent-file";...].
[2021/05/20 17:05:16] Nonexistent file or ill-formed URI!
[2021/05/20 17:05:16] Every possibility failed!
[2021/05/20 17:05:16] Request finished.
END
```
  
Some commands are specific to interactive variables and have been detailed in
[an earlier section](#sec:interactive-variables):

- `var.get` provides the contents of an interactive variable,
- `var.list` lists all the defined interactive variables,
- `var.set` changes the value of an interactive variable.

#### Operators' commands

Above are presented the commands which are available in the telnet server of
every script. But the operators used in a particular script also register
additional commands. This is for instance the case for the `playlist` operator,
which has registered the following commands:

- `main.reload` reloads the playlist,
- `main.skip` skips the current song and goes to the next track,
- `main.next` shows the next songs which the playlist has prepared,
- `main.uri` can be used to retrieve or change the location of the playlist.

Note that the commands are prefixed with `main`, which is the `id` of the
playlist, so that we know which operator we are referring to (no prefix
is added if no `id` is provided). The `request.queue` operator also has
registered a few commands

- `reqs.push` allows adding a new request in the queue, for instance

   ```
reqs.push ~/Music/my file.mp3
27
END
   ```
   
   where the server returns the corresponding rid (`27` in our example),
- `reqs.queue` displays the list of requests in the queue,
- `reqs.remove` takes an rid out of the queue,
- `reqs.skip` skips the current request in the queue,
- `reqs.flush_and_skip` empties the queue and skips the current request.

#### Registering commands {#sec:registering-commands}

You can register your own telnet commands with the `server.register`\indexop{server.register}
function. This function takes as argument the name of the command, and a
function which will be called when the command is issued (the function receives
as argument the argument on the command on telnet, and returns the message that
will be printed after the command has been executed). Optional arguments labeled
`usage` and `description` allow describing the way the command is intended to be
used and what it does, and are used when displaying help.

For instance, suppose that we have three sources `rap`, `rock` and `techno`, and
that we want to be able to switch between them whenever we want by typing the
command "`select rap`", "`select rock`" or "`select techno`" on the telnet. This
can be achieved as follows:

```{.liquidsoap include="liq/server.register.liq" from=header}
```

After enabling the telnet, we declare a reference `selected` to a string
describing the currently selected source (it can be `"rap"`, `"rock"` or
`"techno"`, and is initially the last one). We then define the callback function
`on_select`, which changes the value of `selected` according to its argument. We
then use `server.register` to have `on_select` be called when the `select`
command is typed on the telnet. Finally, we define our radio with a `switch`
which plays the `rap` source when the value of `selected` is `"rap"` and
similarly for other sources. We can then change the played source to `rock` by
typing the telnet command

```
select rock
```

to which the script will answer

```
Source rock selected.
END
```

As another example, the script\indexop{insert\_metadata}

```{.liquidsoap include="liq/server.register-title.liq" from=header to=footer}
```

adds a command so that we can set the title of our `radio` stream by issuing a
command of the form

```
title My new title
```

on the telnet server.

#### Interaction with other programs

The telnet server can be connected to using the usual means (TCP sockets), in
almost every programming language. It is also possible to use commands such as
`telnet` in order to send commands over the commandline. For instance:

```
echo select rock | telnet localhost 1234
```

When the web interface for the telnet server is enabled with `server.harbor()`,
it is also possible to POST the command at the url of the server (by default
[`http://localhost:8000/telnet`](http://localhost:8000/telnet)). You should have
a look at the implementation of `server.harbor` in the standard library if you
want to customize this (e.g. in order to support GET): it is based on
`harbor.http.register`, which is described next.

#### Running commands from scripts

It is also possible to run a server command from within a Liquidsoap script
itself by using `server.execute` function such as

```{.liquidsoap include="liq/server.execute.liq" from=header-a to=footer-a}
```

or

```{.liquidsoap include="liq/server.execute.liq" from=header-b to=footer-b}
```

if you want to separate the command from the argument. This is working even if
the telnet interface for the server is not enabled.

### Web-based interactions {#sec:harbor}

A more and more common way of interacting with other programs and services
nowadays is through the web, and Liquidsoap has support for this. Not only can
we easily fetch webpages and distant files, but we also feature a builtin web
server, called _harbor_, which can be handy in order to expose information on
webpages or implement web services.

#### Making HTTP requests to other sites

\index{HTTP}

We recall that Liquidsoap has integrated support distant files, in particular
through the http and https protocols. This means that you can load a playlist on
some web server by writing something like

```{.liquidsoap include="liq/playlist-http.liq" from=header to=footer}
```

and the playlist can itself consist in a list of urls of files to be played.

It might also happen that you need to retrieve some distant file over http and
https. This can be achieved with the functions `http.get`\indexop{http.get} which takes a url as
argument and returns the contents of the served page as a string. For instance,
you can display the changelog for Liquidsoap with

```{.liquidsoap include="liq/https.get.liq" from=header}
```

The value returned by the function `http.get` also features the following
fields, which can be used to obtain more information about the request:

- `headers` is the list of headers and their value,
- `http_version` is the version of the http protocol we used (typically
  `"1.1"`)
- `status_code` is a standard code for the http protocol indicating the status
  of the answer (for instance, `200` means that everything went on fine and
  `404` means that the page was not found),
- `status_message` is a textual description of the status code.

When making requests, you should always check the status code in order to ensure
that everything went on fine. A value above 400 means that an error occurred:

```{.liquidsoap include="liq/http.get.liq" from=header}
```

Finally, the parameter `headers` of `http.get` can be used to pass extra headers
to the request and the parameter `timeout` controls how long we can take at most
in order to fetch the page (default is 10 seconds).

The http protocol actually defines two main ways of retrieving webpages: GET,
which is handled by the function `http.get` presented above, and POST, which is
handled by the function `http.post`. The POST method is generally used for forms
and takes an argument named `data`, which contains the data we want to pass as
the contents of the form. The way this data is encoded is application-dependent
and should be specified using the `Content-Type` header. For instance, suppose
that we have a script `update_metadata.php` that we can call to update the
metadata on our website. The script

```{.liquidsoap include="liq/http.post.liq" from="# header" to="# footer"}
```

calls it whenever there is a new track, with the metadata of the track encoded
in JSON as data.

Additional useful http functions are `http.head` to only retrieve the headers of
the corresponding GET request, `http.put` and `http.delete` which respectively
perform PUT and DELETE http requests in order to upload or delete a distant
file.

#### Serving static webpages

\index{harbor}

Liquidsoap embeds a webserver which makes it possible for it to serve
webpages. The most basic way of doing so is by making a directory available on
the server using the `harbor.http.static` function. For instance, the line

```{.liquidsoap include="liq/harbor.http.static.liq" from=header to=footer}
```

will make all the files of the `~/Music` directory available at the path
`/music` of the server, which will be made available on the port 8000 of the
local host. This means that a file

```
~/Music/dir/file.mp3
```

will be available at the url

```
http://localhost:8000/music/dir/file.mp3
```

The option `browse=true` makes it so that, for a directory, the list of files it
contains is displayed. If the directory contains html pages, their contents will
be displayed, so that this function can be handy to serve static pages. For
instance, if we have a directory `www` containing a html file `test.html`, we
can register it with

```{.liquidsoap include="liq/harbor.http.static2.liq" from=header to=footer}
```

and browse it at

```
http://localhost:8000/pages/test.html
```

When serving files in this way, it is important that the server knows the kind
of file it is serving. This is automatically detected by default, but it can also
be specified manually with the `content_type` argument of `harbor.http.static`.

#### Serving dynamic webpages

The full power of the harbor server can be used through the
`harbor.http.register.simple` function, which allows serving http requests with
dynamically generated answers. It takes as arguments

- `port`: the port of the server (`8000` by default),
- `method`: the kind of request we want to handle (`"GET"`, `"POST"`, etc.,
  default being `"GET"`),
- the path we want to serve,
- the serving function, aka the handler for requests.

This last handler function generates the answer (typically, a webpage) for a
request. The argument of the handler is a record describing the request. Its
main fields are

- `headers`: a list of headers for the request,
- `body`: a function returning the input data (for POST requests), which we call
  as `request.body()`,
- `method`: the method used to issued the request (`"GET"`, `"POST"`, etc.),
- `path`: the path on which the request was made,
- `query`: the arguments passed on the url,
- `ip`: the address of the client.

For instance, if we go to `http://localhost:8000/test?a=2&b=3`, the `path` will
be `"/test"` and the `query` will be the list `[("a","2"),("b","3")]`. The
handler returns a string which is the http answer (to be precise, this is a
string getter because the answer might be very long and thus split in
parts). This answer has to follow a particular format specified by the http
protocol, and is usually generated by `http.response` which takes as argument
the protocol (HTTP/1.1 by default), the status code (200 by default), the
headers (none by default), the content type and the data of the answer, and
properly formats it. For instance, in the script

```{.liquidsoap include="liq/harbor.http.register1.liq" from=header to=footer}
```

we register the function `answer` on the path `/test` which, when called, simply
prints `It works!` as answer. You can test it by browsing the url

```
http://localhost:8000/test
```

and you will see the message. The function `harbor.http.register.simple` returns
a value whose method `remove` removes the handler, which is useful for a script
which only serves a page for some time. Registering twice a handler for the same
path and method on a port raises an error, so that the old handler should be
removed before registering a new one. We can also easily provide an answer
formatted in HTML:

```{.liquidsoap include="liq/harbor.http.register2.liq" from=header to=footer}
```

The variant `harbor.http.register.simple.regexp` allows registering at once a
handler on every matching a regular expression. For instance, in the following
example, we register a handler on every path _starting_ with `/test`:

```{.liquidsoap include="liq/harbor.http.register3.liq" from=header to=footer}
```

so that if we go to

```
http://localhost:8000/test123
```

we will see the message

```
We are serving /test123.
```

In practice, the handler will often check the path and provide an answer
depending on it.

#### Skipping tracks

What makes this mechanism incredibly powerful is the fact that the serving
function is an arbitrary function, which can itself perform any sequence of
operations in the script. For instance, we have already seen that we can
implement a service to skip the current track on the source `s` with\indexop{skip}

```{.liquidsoap include="liq/source.skip3.liq" from=header to=footer}
```

Whenever someone connects to the url

```
http://localhost:8000/skip
```

the `skipper` function is called, and thus `s.skip()` is executed before
returning a message.

#### Exposing metadata

\indexop{on\_track}

The contents we serve might also depend on values in the script. For instance,
the following script shows the metadata of our `radio` source encoded in JSON:

```{.liquidsoap include="liq/harbor.http.register-last-track.liq" from=header to=footer}
```

We begin by declaring a reference `last_metadata` which contains the metadata
for the last played track. The callback and the web handler run on different
threads, and a single reference read or written on its own is safe, which is why
there is nothing more to do here. Several references updated together need
more care, as explained in [there](#sec:shared-state). Then, we register a
callback so that whenever a new track occurs in `radio` we change the value of
`last_metadata` according to its metadata. And finally, we register at the path
`/metadata` a function which returns a JSON encoding of the last metadata we
have seen. As usual, the metadata can be retrieved by browsing at

```
http://localhost:8000/metadata
```

which will provide an answer of the following form:

```
{
  "genre": "Soul",
  "album": "The Complete Stax-Volt Singles: 1959-1968 (Disc 8)",
  "artist": "Astors",
  "title": "Daddy Didn't Tell Me"
}
```

This could then used by an AJAX backends to fetch the current metadata of our
radio.

#### Enqueuing tracks {#sec:enqueuing}

We can also make use of the arguments of the serving function. For instance, we
want that, whenever we go to an url of the form

```
http://localhost:8000/play?file=test.mp3&title=La%20bohème
```

we play the file `test.mp3` and specify that the title should be "La
bohème". Here, the "real" part of the url ends with `/play`, and the part after
the question mark (`?`) should be considered as arguments, separated by
ampersand (`&`) and passed in the form `name=value`. It should also be noted
that an URL uses a particular, standardized, coding, where `%20` represents a
space. This can be achieved as follows:\index{queue}\indexop{request.queue}

```{.liquidsoap include="liq/harbor.http.register-play.liq" from=header to=footer}
```

We begin by declaring that our radio consists of a requests queue with a
fallback on a default playlist. We then register the function `play` on the path
`/play`. We can then obtain the arguments of the query as the `query` field of
the request which, in the case of the above url will be the following list of
arguments:

```
[("file", "test.mp3), ("title", "La bohème")]
```

Finally, the function pushes the corresponding request into the queue and
answers that this has been performed.

Here, we validate the request by ensuring that the corresponding file
exists. Generally, you should always validate data coming from users (even if
you trust them, you never know), especially when their data ends up in a request,
as it is the case here for `fname`.

#### Setting metadata

As a variant, we can easily make a script which, when an url of the form

```
http://localhost:8000/play?artist=Charles%20Aznavour&title=La%20bohème
```

sets the current metadata of the `radio` source accordingly (the artist will be
"Charles Aznavour" and the title "La bohème"):\indexop{insert\_metadata}

```{.liquidsoap include="liq/harbor.http.register-set-metadata.liq" from=header to=footer}
```

This kind of mechanism can be handy when using inputs such as websockets, which
do not natively support passing metadata. <!-- #515 -->

#### Switching between sources

In [an earlier section](#sec:registering-commands), we have seen how to switch
between a `rock`, a `rap` and a `techno` source using telnet commands. Of
course, this can also be achieved with a web service as follows:\indexop{switch}

```{.liquidsoap include="liq/harbor.http.register-switch.liq" from=header to=footer}
```

Using this script, we can switch to the rap source by going to the url

```
http://localhost:8000/select?source=rap
```

#### Launching jingles

Suppose that you want to be able to easily launch jingles during your show, with
buttons which you could press at any time to launch a particular jingle. More
precisely, we are interested here in playing a file among `jingle1.mp3`,
`jingle2.mp3` and `jingle3.mp3`. In order to do this, we have prepared the
following `jingle.html` file:

```{.liquidsoap include="liq/jingles.html"}
```

Suppose that we serve this page at the url

```
http://localhost:8000/jingles
```

When we go there, we see three buttons like this

![](img/jingle-buttons.png)

Moreover, if we click on the button "Jingle 3", the page will fetch the url

```
http://localhost:8000/jingles?number=3
```

and similarly for other buttons. Now, we can achieve what we want with the
following script:

```{.liquidsoap include="liq/harbor.http.register-jingles.liq" from=header to=footer}
```

Here, we suppose that we already have a `radio` source. We begin by adding a
queue `jingle_queue` on top of the radio. We then serve the path `/jingles` with
function `jingles`: if there is a `number` argument, we play the file
`jingleN.mp3` where `N` is the number passed as argument, otherwise we simply
display the page `jingles.html`.

Since we use a request queue, we cannot play two jingles at once: if we press
multiple buttons at once, the jingles will be played sequentially. If instead of
jingles you have some sound effects (for instance, laughter, clapping, etc.),
you might want to play the files immediately. This can be achieved by using
`request.player`\indexop{request.player} instead of `request.queue` to play the
jingles (and the method to play them is then `play` instead of `push`).

#### Low-level API

An alternative API for handling requests, more in the node/express style, is
provided by the function `harbor.http.register` (note that there is no `.simple`
in the end). The arguments are pretty similar to those of
`harbor.http.register.simple` excepting that the handler now takes two arguments:

- the request as before, and
- a response record whose fields can be called to build the answer.

A typical handler will first call the field `content_type` of the response to
set the content type and then make a calls to the field `data` in order to
output data:

```{.liquidsoap include="liq/harbor.http.register.nosimple.liq" from=header to=footer}
```

#### Limitations and configuration

When using Liquidsoap's internal http server harbor, you should be warned that
it is not meant to be used under heavy load. Therefore, it should not be exposed
to your users/listeners if you expect many of them. In this case, you should use
it as a backend/middle-end and have some kind of caching between harbor and the
final user.

Because of this, extra-care should be taken when exposing harbor. An external
firewall should preferably be used, but the following configuration options can
help:

- `settings.harbor.bind_addrs`: list of IP addresses on which harbor should
  listen (default is `["0.0.0.0"]` which means any address),
- `settings.harbor.max_connections`: maximum number of connections per port
  whose request is still being read (128 by default): further connections are
  closed until one of them is done,
- the `transport` argument of the harbor operators, which should be given an
  `http.transport.ssl` if you want https connections, as we have seen in
  [there](#sec:input.harbor).

Security {#sec:security}
--------

\index{security}

Suppose that your radio has been running for a while. A DJ connects from home, a
website pushes the requests of the listeners, and a friend maintains one of the
playlists. Each of them sends data to your script, and you should know what this
data can do.

Liquidsoap takes care of the people nobody vouched for. A client which has not
given the right password, or a file which is badly encoded, cannot run a command
on your machine, cannot read a file your script did not name, and cannot stop
your stream. The rest depends on your script, which is a program like any other:
it runs the commands, reads the files and opens the ports you tell it to. We go
through the questions you should ask yourself.

### Who can connect?

Each server started by your script is a door to your machine. For harbor, the
door is guarded by a password or by your own `auth` function, as we have seen in
[there](#sec:input.harbor). The functions you register with
`harbor.http.register` are called for everybody, so that a page which skips the
current track skips it for anyone who knows its url.

The telnet server has no password at all. Anyone who can connect to it can push
a request in a queue, and a request can run a command, as we will see below.
This is why it only accepts connections from the local host by default. Keep it
this way, and remember that every user and every program of this host can
connect to it. If you need to control the radio from another machine, connect to
the host with `ssh` first.

### Who chooses what is played?

An uri is more than the name of a file. The protocols we have seen in
[there](#sec:protocols) also apply to the uris found in playlists and in request
queues, and the `process` protocol runs a command. If the playlist maintained by
your friend contains the line

```
process:wav,rm -rf ~ && cp test.wav $(output)
```

then your home directory is erased when the track is prepared. You should thus
only play the playlists of people whom you would allow to run commands on your
machine, and fetch distant playlists with `https`, so that nobody can change
them on the way.

When the uri comes from someone you do not know, such as a listener using your
website, do not push it directly. The safest way is to let the listener choose a
number in a list of songs you prepared. At the very least, check that the uri is
the name of an existing file, as we did with `file.exists` in the function
`play` of [there](#sec:enqueuing): an uri beginning with `process:` is not, and
is thus refused.

### Where does this string go?

A string is harmless until it is inserted in a text which is read by another
program. Interpolation, as in `"#{x}"`{.liquidsoap}, inserts the value as it is,
so each kind of text needs its own function:

- for a program, pass the value in the `args` argument of `process.run`, or use
  `process.quote` inside a shell command, as detailed in
  [there](#sec:shell-security),
- for an url, use `url.encode`\indexop{url.encode},
- for a webpage, use `string.escape.html`\indexop{string.escape.html}: the title
  of a song is written by whoever encoded the file, and can contain a script,
- for a database, use `sqlite.escape`\indexop{sqlite.escape}.

### Who knows the passwords?

The password `hackme` is known to everybody, and should be changed everywhere it
is the default: in Icecast, in `input.harbor` and in `output.icecast`. A
password sent over a connection which is not encrypted can be read on the way,
so use `https` when the DJs connect through the internet.

Your passwords should not appear in the script if you share it, nor in the logs
if you send them to someone in order to get some help. The values listed in
`settings.log.secrets` are replaced by `<redacted>` in every line of the logs.
For instance, we can read the password from the environment variable
`RADIO_PASS` and hide it from the logs with

```{.liquidsoap include="liq/log-secrets.liq" from=header to=footer}
```

### What if something goes wrong?

You should limit what can be lost. Do not run Liquidsoap as the administrator
(`root`) of the machine. Create a user for the radio, which can read your music
and write your recordings, and nothing more. The sandbox presented in
[there](#sec:shell-security) does the same for the programs run by your script.

Finally, keep Liquidsoap up to date, as well as the libraries it uses, such as
FFmpeg, which reads all the files you play. The security problems which were
found in Liquidsoap, and the versions which fix them, are listed on [the
website](https://www.liquidsoap.info/security/).

You should also notice when something goes wrong: a DJ who connects at an
unusual hour, a playlist which keeps failing, a number of listeners which does
not look right. Watching your radio is the subject of [the next
section](#sec:monitoring).

Monitoring and testing {#sec:monitoring}
----------------------

If you have read this (long) chapter up to there, you should now have all the
tools to write the script for the radio you have always dreamed of. Now it is
time to test this script to ensure that it performs as expected. We give here
some functions that you can use to check that your script is running correctly.

### Metrics {#sec:metrics}

In order to ensure that your script is running alright at all times and perform
forensic investigation in case of a problem, it is useful to have _metrics_\index{metrics}
about the script: these are data, often numeric data, which indicate relevant
information about the stream production.

#### Useful indicators

The _power_ of the stream can be obtained with the `rms`\index{RMS} operator, which adds to
a source an `rms` method which returns the current rms. Here, rms stands for
_root mean square_ and is a decent way of measuring the power of the sound. This
value is a float between 0 (silent sound) and 1 (maximally loud sound). It can
be converted to decibels, which is a more usual way of measuring power using the
`dB_of_lin` function. For instance, the script

```{.liquidsoap include="liq/rms.liq" from=header to=footer}
```

will print the power in decibels of the source `s` every second.

Another measurement for loudness of sound is LUFS\index{LUFS} (for _Loudness Unit Full
Scale_). It is often more relevant than rms because it takes in account the way
human ears perceive the sound (which is not homogeneous depending on the
frequency of the sound). It can be obtained quite in a similar way:

```{.liquidsoap include="liq/lufs.liq" from=header to=footer}
```

The current BPM\index{BPM} (number of _beats per minute_, otherwise known as tempo) of a
musical stream can be computed in a similar way:

```{.liquidsoap include="liq/bpm.liq" from=header}
```

We can also detect whether the stream has sound or is streaming silence the using
`blank.detect` operator:

```{.liquidsoap include="liq/blank.detect2.liq" from=header to=footer}
```

Other useful information for a particular source `s` can be obtained using the
following methods:

- `s.is_up`: whether Liquidsoap has required the source to get ready for streaming,
- `s.is_ready`: whether the source has something to stream,
- `s.time`: how much time (in seconds) the source has streamed,
- `s.callbacks_count`: how many callbacks the script has registered on the
  source, as pairs of a callback name and a count. A count which keeps growing
  is the sign of a function which registers on a source without releasing what
  it registered, as we have described in
  [there](#sec:transitions-sources). This one is worth watching on a radio which
  is meant to run for months.

Memory is worth watching too. The function
`runtime.memory()`\indexop{runtime.memory} returns how much memory the process
uses, with a `pretty` method giving the same
figures as readable strings:

```{.liquidsoap include="liq/runtime.memory.liq" from=header to=footer}
```

The same information is available on the telnet server, with the command
`runtime.memory`.

#### Exposing metrics

Once we have decided upon which metrics we want to expose, we need to make them
available to external tools. For instance, suppose that we have a source `s` and
that we want to export readyness, RMS and LUFS as indicators. We thus first
define a function which returns the metrics of interest as a record:

```{.liquidsoap include="liq/metrics.liq" from=header}
```

We can then export our metrics in a file, which can be performed with

```{.liquidsoap include="liq/metrics-file.liq" from=header to=footer}
```

Alternatively, metrics can be exposed using the webserver with

```{.liquidsoap include="liq/metrics-harbor.liq" from=header to=footer}
```

#### Prometheus

If you need a more robust way of storing and exploring metrics, Liquidsoap has
support for the [Prometheus](https://prometheus.io/)\index{Prometheus} tool,
which is dedicated to this task. Suppose that we have two sources named `radio1`
and `radio2` for which we want to export the RMS. We first need to declare that
we want to use Prometheus and declare the port we want to run the server on:

```{.liquidsoap include="liq/prometheus.liq" from=header-a to=footer-a}
```

We are then going to declare a new kind of metric (here the RMS) using the
function `prometheus.gauge` function:

```{.liquidsoap include="liq/prometheus.liq" from=header-b to=footer-b}
```

The type of `prometheus.gauge` is

```
(help : string, labels : [string], string) -> (label_values : [string]) -> (float) -> unit
```

this means that

- we first need to apply it to `help`, `labels` and the name of the gauge in
  order to create a new kind of gauge (here, the "RMS gauge"),
- we can apply the resulting function to `label_values` in order to create an
  instance of this gauge (we would typically do that once for every source of
  which we want to record the RMS),
- we finally obtain a function which takes a float as argument and can be used
  to set the value of the gauge.

In our case, we create two instances of the RMS gauge, one for each source:

```{.liquidsoap include="liq/prometheus.liq" from=header-c to=footer-c}
```

Finally, we set the value of the gauges at regular intervals:

```{.liquidsoap include="liq/prometheus.liq" from=header-d to=footer-d}
```

We also provide two variants of the function `prometheus.gauge`:

- `prometheus.counter` which increases a counter instead of setting the value of
  the gauge,
- `prometheus.summary` which records an observation.

Additional we provide the function `prometheus.latency` which can be used to
monitor the internal latency of a given source.

On top of prometheus, [Grafana](https://grafana.com/) offers a nice web-based
interface. The reader interested in those technologies is advised to have a look
at the [`srt2hls`](https://github.com/mbugeia/srt2hls) project which builds on
Liquidsoap and those technologies.

### Testing scripts

We provide here a few tips in order to help with the elaboration and the testing
of scripts.

#### Logging

\index{log}

A first obvious remark is that you will not be able to understand the problems
of your radio if you don't know what's going on, and a good way to obtain
information is to read the logs, and write meaningful information in those. By
default, the logs are printed on the standard output when you run a script. You
can also have them written to a file with

```{.liquidsoap include="liq/log-file.liq" from=header to=footer}
```

where the second line specifies the file those should be written to. On a
server which already collects the logs of every service, you will rather want
them in syslog\index{syslog}, which is

```{.liquidsoap include="liq/log-syslog.liq" from=header to=footer}
```

together with `settings.log.syslog.facility` (`"DAEMON"` by default),
`settings.log.syslog.level` and `settings.log.syslog.program`, which is the name
under which the messages appear. A typical
log entry looks like this:

```
2021/04/26 09:18:46 [request.dynamic.1:3] Prepared "test.mp3" (RID 0).
```

It states that on the given day and time, an operator `request.dynamic` (the
suffix `.1` was added because there are multiple operators of this kind, to
distinguish between them) has issued a message at level `3` (important) and the message is
"`Prepared "test.mp3" (RID 0).`", which means here that a request to the file
`test.mp3` is about to be played and has rid 0.

We recall that there are various levels of importance for information:

1. a critical message (the program might crash after that),
2. a severe message (something that might affect the program in a deep way),
3. an important message,
4. an information, and
5. a debug message (which can generally be ignored).

By default, only messages with importance up to 3 are displayed, and this can be
changed by setting the `log.level` configuration:

```{.liquidsoap include="liq/log.level.liq" from=header}
```

You can log at various levels using the functions `log.critical`, `log.severe`,
`log.important`, `log.info` and `log.debug`. Those functions take an optional
argument `label` which will be used as "operator name" in the log. For instance,

```{.liquidsoap include="liq/log.liq" from=header to=footer}
```

will add the following line in the logs:

```
2021/04/26 09:28:18 [testing:2] This is my message to you.
```

You should try to use priorities meaningfully: you will soon that at a high
level such as 5 (debug) you get quite precise information, but the drawback is
that you often actually get too much information and it is difficult to find the
important one.

The telnet server (see [above](#sec:telnet)) can also be useful to obtain
information such as the song currently playing on a particular source. In
particular, `request.trace` can sometimes be used to understand why a particular
request has failed to be played (be it because there was an error in the path or
a failure of the network...).

#### Generating sound

Apart from reading the logs, the way you are generally going to test and debug
your scripts is by using your ears. The simplest way to generate sound is by
having a few music files at hand that you know well. Another very efficient way
to generate easily recognizable sound is by generating sines, with different
frequencies for different events. Those can be generated with the `sine`\indexop{sine}
operator where the `duration` argument specifies the length of the track
(infinite by default) and the unlabeled argument specifies the frequency. For
instance, we can test the `fallback` operator as follows:

```{.liquidsoap include="liq/test-fallback.liq" from=header}
```

We have two sources: `s1` is a high-pitched sine lasting for 2 seconds and `s2`
is an infinite medium-pitched sine. We play the source `s` which is `s1` with a
fallback on `s2`. If you listen to it, you will hear 2 seconds of high frequency
sine and then medium frequency sine:

![](fig/test-fallback.pdf)

This can be particularly handy if you want to test faded transitions in fallback
for instance. If you want to vary the kind of sound, the operators `square` and
`saw` take similar parameters as `sine` and produce different sound waves.

Sines can also be generated by special requests using the `synth`\indexop{synth} protocol,
which are of the following form:

```
synth:shape=sine,frequency=440,duration=1
```

The parameters for the request are the shape of the generated sound wave (which
can be `sine`, `saw`, `square` or `blank`, the default being `sine`), the
frequency in Hz (440 by default) and the duration in seconds (10 by
default). For instance, we can test request queues with the script

```{.liquidsoap include="liq/test-queue.liq" from=header}
```

Our main source `s` consists of a request queue `q` with a fallback on a
mid-pitched sine. After 2 seconds, we push on the request queue a high-pitch
sine for 3 seconds. The frequency of what we hear will thus be

![](fig/test-queue.pdf)

As a variant on sines, the `metronome`\indexop{metronome} operator is sometimes useful: it
generates sine beeps at fixed rate (one every second, or 60 bpm, by
default). This can be used to measure time with your ears. For instance, in the
above example, if you replace the definition of the default source `d` by

```{.liquidsoap include="liq/test-queue2.liq" from=header to=footer}
```

you will be able to observe that the request is played slightly after the second
second: this is because the request takes some time to be processed (we have to
synthesize the sine!).

#### Generating events

\index{thread}

The previous example should have made it clear that the function `thread.run` is
quite useful to generate "events" such as pushing in a queue. Apart from the
function to run, `thread.run` takes the following arguments:

- `delay`: after how much time (in seconds) the function should be executed,
- `every`: how often (in seconds) the function should be called (by default, the
  function is only called once),
- `on_error`: a function called with the error when the function we gave raises
  one. The error is then silenced, unless `on_error` raises it again,
- `domain`: the worker of the scheduler on which to run the function, as
  reported by `runtime.domain()`. Every rerun stays on that worker.

Threads run on several cores at once, so two functions which share a reference
can run at the same moment. The language chapter explains how to write that
safely, in [there](#sec:shared-state).

A word about where those threads come from. Liquidsoap keeps a pool of workers
which pick up whatever is due. It starts with two of them, which is all most
scripts ever need, and adds one whenever tasks keep finding every worker busy,
up to `settings.scheduler.domains`, which is the number of cores by default.
The functions given to `thread.run` run on separate threads, so that a slow
network call never holds a worker. Liquidsoap creates those threads when they
are needed and stops the ones which stay idle. At most
`settings.scheduler.blocking_tasks` (64 by default) of the functions run at the
same time, and the next one waits for one of them to finish. The setting
`settings.scheduler.legacy` brings back the fixed queues of the older scheduler,
and the `settings.scheduler.*_queues` settings only apply when it is set.

Typically, suppose that we want to test a function `handle_metadata` which logs
the metadata of a source `s`. In order to test it, it can be boring to wait for
the next track. We can use the telnet in order to skip the current track of the
source by issuing a skip command. Even better, we can automate the skipping
every 10 seconds with `thread.run` as follows:

```{.liquidsoap include="liq/test-metadata.liq" from=header}
```

The `thread.run` function can be used to execute a function regularly according
to the time of the computer. But, sometimes, it is more convenient to run the function
according to the internal time of a particular source, which can be achieved
with the `source.run` function: this function takes similar arguments as
`thread.run`, but also a source which should be taken as time reference. For
instance, suppose that you have a source `s2` which is in a fallback and that
you want to skip it every 10 seconds when it is playing (and not skip when it is
not playing). This is achieved with

```{.liquidsoap include="liq/test-source.run.liq" from=header}
```

In this example, the internal time of the source `s2` will not advance when it
is not selected by `fallback`, and the source will thus not be skipped when this
is the case.

#### Generating tracks

\index{track}

We have seen above that we can generate short tracks by regularly skipping a
source. Since this is quite useful to perform tests (transitions, metadata
handling, switching between sources, etc.), Liquidsoap provides various
operators in order to do so.

- `skipper` takes a source and skips the track at regular intervals, specified
  by the argument `every`:
  
  ```{.liquidsoap include="liq/skipper.liq" from=header to=footer}
  ```
  
  (its implementation was essentially given above),

- `chop` takes a source and inserts track boundaries at regular intervals
  (specified by the argument `every`), with given metadata:
  
  ```{.liquidsoap include="liq/chop.liq" from=header to=footer}
  ```

- `accelerate` plays a stream at faster speed by dropping or repeating frames,
  the speeding factor being given by the `ratio` argument, which specifies how
  many times we should speed up the stream:
  
  ```{.liquidsoap include="liq/accelerate.liq" from=header to=footer}
  ```

<!--
Full example (already presented, we only want to show the first part here)...:

```{.liquidsoap include="liq/jingles-metadata.liq"}
```
-->

#### Availability of sources

\index{availability}

We sometimes want to simulate sources which are not always available. For
instance a live show which is only available when a client connects to some
`input.habor`, or a microphone capture with `blank.strip(input.alsa())` which is
only available when the microphone is switched on and someone is talking. Such a
`live` source can be simulated using the `source.available`\indexop{source.available} operator which makes
a source available or not depending on a condition. For instance, in the script

```{.liquidsoap include="liq/test-live.liq" from=header}
```

we have a live source `live` with a fallback to a playlist. We use a thread to
make the `live` source available only 5 seconds every 10 seconds:

![](fig/test-live.pdf)

Another way to achieve this is as follows:

```{.liquidsoap include="liq/test-live2.liq" from=header}
```

We use the `time.up` function, which counts the time in seconds since the
beginning of the execution of the script, with the `mod 10.` operator which
forces the counting to go back to 0 every 10 seconds: thus `time.up() mod 10.`
is greater than 5 for 5 seconds every 10 seconds, as desired.

The same tricks can be used to make a source silent for 5 seconds every 10
seconds, by amplifying with 1 or 0, in order to test `blank.strip` for instance:

```{.liquidsoap include="liq/test-blank.strip.liq" from=header}
```

#### Simulating slow sources

In order to simulate sources which are slow to produce a stream (because of a
high CPU load, because of a network lag, etc.), one can use the `sleeper`\indexop{sleeper}
operator. It takes a `delay` argument which indicates how much time it should
take to produce 1 second of audio. For instance, in the script

```{.liquidsoap include="liq/sleeper.liq" from=header}
```

we simulate a sine which takes 1.1 second to produce 1 second audio. Because the
sound production is slower than realtime, you will soon hear glitches in the
audio, as well as see log messages such as

```
2020/07/29 11:13:05 [clock.output.pulseaudio:2] Latency is too high: we must catchup 0.86 seconds!
```

which indicate that the script is too slow to produce the stream.

A typical way to address those issues is to perform buffering, with the `buffer`
operator, which will compute parts of the stream in advance in order not to be
affected by small slowdowns. Liquidsoap also offers the `buffer.adaptative` which
will buffer and read the buffered data at low or high speed in order to
accommodate for delays. This can be clearly heard in the following example:

```{.liquidsoap include="liq/sleeper2.liq" from=header}
```

You can hear that there are no audio glitches anymore, and that the frequency of
the sine lowers progressively, because the buffered sound is progressively read
more slowly in order to counter-balance the slow production of the sound.

### Profiling

Liquidsoap features a builtin _profiler_\index{profiler}, which records the time spent in all
"pure Liquidsoap" functions (i.e. excluding encoding of audio and video). It can
be enabled by calling `profiler.enable()` and then the profiling statistics can
be retrieved at any time with `profiler.stats.string()`. This string is of the
form

```
function     self              total             calls

>=           0.089581489563    0.105806589127    1505 
not          0.0818383693695   0.0821418762207   4    
if           0.0422260761261   0.40462064743     1515 
f            0.0353031158447   0.233139276505    5802 
+            0.0283164978027   0.0377352237701   5796 
next         0.0172562599182   0.0172562599182   2028 
```

and consists in a table, where each line corresponds to a function, and the
columns indicate

- `function`: the function name,
- `self`: the time spent in the function, excluding the time spent in function
  calls,
- `total`: the time spent in the function, including the time spent in function
  calls,
- `calls`: the number of time the function was called.

For instance, in the script

```{.liquidsoap include="liq/average-rms.liq" from=header to=footer}
```

we want to compute the average rms of a source `s`. We thus store the current
rms in a list `rmsl` every 0.01 second. Every second, we call a function
`mean_rms` which computes the average of the list of `rmsl` and print the
result. Every 10 seconds, we print the profiling statistics. You will see that,
because the list `rmsl` grows over time, the script spends more and more time in
the function `+` (in order to compute the average).

Going further {#sec:further-workflow}
-------------

\index{standard library}

A great way to learn more Liquidsoap tricks is to read the code of the standard
library. For instance, we have already mentioned that even advanced functions
are defined in there such as the `playlist` operator (in `playlist.liq`),
interactive values (in `extra/interactive.liq`) or the `normalize` operator (in
`audio.liq`). In this section, we present some more advanced topics.

### Operations on sources {#sec:source-methods}

\index{source!methods}

If you have a look at the help of the function `sine`, you will notice that it
has quite a number of methods. In fact, all the functions producing sources have
those methods, some of which we have already seen, and we detail those
here.

Some methods provide information about the source.

- `fallible`: indicates whether a source may fail or not. For instance,

  ```{.liquidsoap include="liq/fallible-sine.liq" from=header}
  ```
  
  will always print `false` because the sine source will never fail, but
    
  ```{.liquidsoap include="liq/fallible-input.harbor.liq" from=header}
  ```
  
  will print `true`, because a `input.harbor` source may fail (when nobody is
  connected to it).
- `id`: returns the identifier of the source.
- `is_up`: indicates whether the source has been prepared to start streaming.
- `is_ready`: indicates whether the source has something to stream (it should
  always be true for infallible sources).
- `remaining`: returns an estimation of remaining time in the current track.
- `time`: returns the source's time, i.e. for how long it has played.

Some methods allow registering functions called on some events.

- `on_metadata`: registers a function to be called on metadata (see
  [there](#sec:on-metadata)).
- `on_track`: registers a function to be called on new tracks (see
  [there](#sec:on-metadata)).
- `on_shutdown`: register a function to be called when the source shuts down.

Some methods allow performing actions on the source.

- `seek`: seek forward and returns the amount of time effectively seeked, see
  also [earlier](#sec:seeking). The argument is given in seconds relative to
  current position, so that a negative value instructs seeking backward. Seeking
  is not available on every source (e.g. we cannot seek on an `input.http`
  source). The following script will loop in the first 10 seconds of the
  source `s`:

  ```{.liquidsoap include="liq/seek.liq" from=header}
  ```
  
  Namely, after 10 seconds of playing, we seek 10 seconds backwards.

- `skip`: skip to the next track.
- `shutdown`: deactivate a source.

### Composing sources {#sec:composition}

\index{composition}

The operators which pick one source among several, `fallback`, `switch`,
`rotate` and `random`, all do the same thing: at any moment, they select one of
their sources and play it. The interesting part is not the selection itself, but
what happens _between_ two sources, when one stops being played and another
takes over. This is what we call a _handoff_\index{handoff}.

The way the handoff should go is not specified by the switching operator, but
rather by the two sources which are involved in it. Every source carries a
handful of methods, its _composition methods_\index{composition!method}, which
say how it wants to be left and how it wants to be entered. This is the reason
why the examples of this chapter needed almost no configuration: a playlist and
a live input want different things, and they say so themselves.

#### File sources and live sources

The main distinction is between the sources which play files, such as `playlist`
or `single`, and the sources which produce a stream on their own and cannot be
asked to wait, such as `input.harbor` or `input.alsa`. Every source has a
`composition_type`\indexop{composition\_type} method whose value is either
`"file"` or `"live"`, and it is determined for us: the inputs which run on their
own are live, and everything else is a file source. The operators which wrap a
source inherit its type, and the operators which combine several of them are
file sources only when all of their children are. We can always ask a source
what it settled on:

```{.liquidsoap include="liq/composition_type.liq" from=header}
```

In two cases, the automatic choice might not be what we want. The `buffer`
operator reports `"live"` even around a playlist, because it is a generator
running on its own clock and has no child to inherit from: whenever we use it to
resolve a clock conflict around file content, we should say so. The other case
is a relay: `input.http` is live by default, being an input which runs on its
own, but if the stream we are relaying is itself a playlist of songs, we would
rather wait for the end of a track. In both situations, we can set the type
ourselves:

```{.liquidsoap include="liq/composition-relay.liq" from=header to=footer}
```

#### Interrupting a track

Whether a source may be cut in the middle of a track is controlled by its
`track_sensitive`\index{track!sensitive} method, which we have already used a
couple of times: it is `true` for file sources and `false` for live ones. The
rule which governs a handoff is that a source which is still playing is cut into
_only when at least one of the two sources involved does not need to wait_, i.e.
has `track_sensitive` set to `false`. Otherwise, the switch waits for the end of
the current track.

Both sources have their say, which is quite convenient: adding a live show to a
`fallback` never changes the way two playlists hand over to each other, because
that particular handoff does not involve the live source at all. This is also
the reason why the request queue of [there](#sec:request.queue) had to be marked
explicitly: a queue plays files, just like the playlist it interrupts, so
neither of the two would ever have given way to the other.

A song which is interrupted in this way is not chopped off but faded out below
the source which is taking over, as described in
[there](#sec:transitions-sources).

The operators `rotate` and `random` never interrupt a track: they ignore the
`track_sensitive` method of their sources and always wait for the end of the
current track. We have seen in [there](#sec:jingles) how to interrupt them with
a live source.

#### The other composition methods

Three more methods are worth knowing about:

- `weight`\index{weight} says how much of the stream a source should be given by
  the `rotate` and `random` operators, and defaults to `1`: this is what we used
  in order to insert one jingle every few tracks in [there](#sec:jingles),
- `single`\index{single} forbids selecting a source for two consecutive tracks,
  which is handy to make sure that we never hear the same jingle twice in a row,
- `replay_metadata`\index{metadata!replay} controls whether the metadata of the
  entering source should be sent again when it is selected, so that our
  listeners know what is playing even when the source is resuming a track it had
  already announced. It is `true` by default, and replayed metadata never
  overwrites the metadata which the source provides itself.

A source can finally describe its handoff entirely by itself, through the
`on_select` and `on_leave` methods: this is how we programmed our own
transitions between sources in [there](#sec:transitions-sources). In order to
see what a given source is actually using, we can have a look at the
`Composition` section of its documentation, for instance with `liquidsoap -h
playlist`.

### Clocks {#sec:clocks-ex}

In order to avoid synchronization issues, Liquidsoap maintains
_clocks_\index{clock}, which handle how time flows for operators. Their general
role is described in [there](#sec:clocks), and we focus here on the practical
situations where clocks require your attention.

By default, a clock runs in _automatic mode_\index{clock!automatic}: at the
beginning of each streaming cycle, it looks at the sources it animates for a
_synchronization source_\index{synchronization source}, an operator which
imposes the pace at which data is produced. A hardware operator such as
`input.alsa` or `output.pulseaudio` waits on the timer of the soundcard. A
network input such as `input.srt` reads the timestamps of the packets it
receives. Sources which read files or generate sound, such as `playlist`,
`single`, `sine` and `blank`, impose no pace of their own, and the clock is then
led by the CPU: it advances at real-time speed, sleeps when it is ahead, and
catches up when it is behind, printing a warning in the logs. You can also ask
for a given mode explicitly, with `clock.create`, but automatic mode is what you
want in nearly every script.

#### Synchronization conflicts

Every synchronization source has its own pace. The ALSA card delivers frames at
the rate of its own quartz, the SRT input delivers them at the rate written in
the packets, and the two rates are never exactly equal. A clock can honor one of
them. When two of them are producing data at the same moment in the same clock,
the clock has no way to tell whether it is going fast enough, and Liquidsoap
reports an error rather than pick one of the two paces.

Two synchronization sources may still share a clock, as long as only one of them
produces data at a time. A `fallback` between an SRT input and a local
microphone works perfectly for instance:

```{.liquidsoap include="liq/clock-srt-alsa-fallback.liq" from=header}
```

Liquidsoap uses whichever source is available, only one of the two is ever
active, and the pace is never ambiguous.

The conflict arises when both sources are asked for data at the same moment.
Liquidsoap detects the conflict at startup, or later on, when a new source
enters the graph during a crossfade transition for instance. As a simple static
example, the script

```{.liquidsoap include="liq/clock-alsa-pulseaudio-full.liq" from=header}
```

stops as soon as both outputs have opened their soundcard, with a message of the
form

```
[clock.output.alsa:2] Source output.pulseaudio failed (no handler): Clock output.alsa has multiple synchronization sources. Do you need to set self_sync=false?
[clock.output.alsa:2] Sync sources:
[clock.output.alsa:2]   alsa, from output.alsa
[clock.output.alsa:2]     ...
[clock.output.alsa:2]   pulseaudio, from output.pulseaudio
[clock.output.alsa:2]     ...
```

The message names the clock, and lists the two sources which are fighting over
it, each followed by the place in the script where it was created.
There are two ways to fix this.

#### Using buffers

This is the most robust solution. The `buffer`\indexop{buffer} operator sits
between two clocks and accumulates precomputed audio, which absorbs the
difference of pace between the two devices. It accepts the following optional
arguments:

- `buffer`: how much audio to accumulate in advance (1 second by default),
- `max`: the maximum size of the buffer (10 seconds by default),
- `add_track_mark`: whether to insert a track mark when the buffer becomes
  available again after having run dry (`true` by default),
- `replay_metadata`: whether to send the last metadata again at that moment
  (`true` by default), so that our listeners are told what is playing after a
  hole in the stream.

Wrapping one side in a buffer resolves the conflict:

```{.liquidsoap include="liq/clock-alsa-pulseaudio2-full.liq" from=header}
```

The ALSA output now lags about 1 second behind PulseAudio, which is the price of
buffering. When the two devices differ in pace for a long time, the buffer
eventually runs dry or overflows. The operator `buffer.adaptative` then helps:
it adjusts the playback rate to keep the buffer at the right level, at the cost
of a slight pitch shift.

#### Disabling self-synchronization

Another solution consists in passing the argument `self_sync=false` to one of
the two operators, which asks the operator to give up its synchronization role
and let the other one lead the clock:

```{.liquidsoap include="liq/clock_safe2.liq" from=header}
```

Here, `input.alsa` cedes synchronization to `output.pulseaudio` and no buffer is
needed. This works fine in most situations. However, the two devices run on
slightly different quartzes, so the timing will drift and you will eventually
hear a glitch. We do not recommend `self_sync=false` for a radio which is meant
to run for months.

#### Operators that require a stable clock

Some operators, such as `crossfade` and `stretch`\indexop{stretch}, need to
produce audio at a rate which is not the rate at which they consume it: a
crossfade reads the end of a track and the beginning of the next one at the same
time, and `stretch` plays a source faster or slower than it arrives. Both of
them therefore run their input in a clock of their own, which they advance at
their own rate. A source which imposes its own pace cannot be advanced
in this way, so passing a hardware source directly will fail:

```{.liquidsoap include="liq/clock-alsa-crossfade.liq" from=header}
```

```
Error 7: Invalid value:
This source may control its own latency and cannot be used with this operator.
```

The fix is to wrap the hardware source in a `buffer()`, which gives the operator
a source it can read at its own pace:

```{.liquidsoap include="liq/clock-crossfade-fix.liq" from=header}
```

#### Decoupling latencies

Clocks are also worth separating when no conflict is involved, in order to keep
a slow or unreliable output away from the rest of the script. Consider a
microphone which we save to a backup file and stream to Icecast at the same
time:

```{.liquidsoap include="liq/clock-decoupling.liq" from=header}
```

All the sources here share the ALSA clock. When the Icecast connection is slow
or drops, it holds the ALSA clock back, which leaves gaps in the backup file and
loses microphone frames. Wrapping the Icecast output in a `buffer()` puts the
Icecast output in a clock of its own:

```{.liquidsoap include="liq/clock-decoupling2.liq" from=header}
```

The ALSA clock now advances on its own, and the recording and the backup file
are unaffected by whatever happens on the network. The `mksafe` is necessary
because the buffered side runs in a different clock: when `mic` becomes
unavailable, the Icecast output needs something to play.

#### Encoding in parallel

Clocks advance independently of each other, so sources which live in different
clocks encode at the same time, on different cores. This is worth doing for video,
which is by far the most expensive thing a streaming script does.

Consider encoding two video files:

```{.liquidsoap include="liq/clock-parallel-encodings.liq" from=header}
```

Since `a` and `b` share the same clock, they are encoded one after the other, on
a single core:

![](img/encoding1.png)

We can give `b` a clock of its own with
`clock.assign_new`\indexop{clock.assign\_new}:

```{.liquidsoap include="liq/clock-parallel-encodings2.liq" from=header}
```

which lets both encoders run at the same time, and often doubles the throughput:

![](img/encoding2.png)

If both outputs encode a common source, a `buffer()` is still required to bridge
the two clocks:

```{.liquidsoap include="liq/clock-parallel-encodings3.liq" from=header}
```

In this case, small glitches are possible when the two clocks drift enough to
overflow or underflow the buffer.

Incidentally, the FFmpeg encoders decide by themselves how many threads they
use, and they generally decide well. Pass `threads=1` to an encoder when you
would rather keep the cores for something else, for instance when several
encoders already run in parallel as above. The setting
`settings.ffmpeg.scaling_threads` does the same for the rescaling of video
frames, which happens outside of the encoders.

### Offline processing {#sec:offline-processing}

Liquidsoap has some support for writing standalone scripts, for instance to
automate some processing on audio files. Those will typically begin with

```
#!/usr/bin/env -S liquidsoap -q
```

which means that the rest of the script should be executed by the default
command `liquidsoap`, with the `-q` argument passed in order to avoid printing
the usual log messages.

#### Retrieving commandline arguments

\index{argument!commandline}

The arguments of the script can be obtained with the `argv`\indexop{argv} function which takes
a number _n_ and returns the _n_-th argument. This means that if your script is
called `myscript.liq` and you run

```
./myscript.liq arg1 arg2
```

then `argv(1)` will return `"arg1"`, `argv(2)` will return `"arg2"` and
`argv(3)` will return `""` (the empty string is returned by default when there
is no such an argument). If you run your script with `liquidsoap` instead, the
arguments in `argv` are those which are after the "`--`" argument. For instance,
if we run

```
liquidsoap mylib.lib myscript.liq -- arg1 arg2
```

the arguments in `argv` are going to be `"arg1"` and `"arg2"`, as above.

#### Deactivating synchronization

Another useful trick to process files in scripts is to assign a clock to the
output with `sync="none"` as parameter: this will make Liquidsoap assume that
the operator is taking care of synchronization on its own, and thus produce the
stream as fast as the CPU allows. This means processing a 5 minutes mp3 file
will not take 5 minutes, but will be performed as fast as possible.

For instance, we have used this in the following script `convert2wav` which, as
its name indicates, converts any audio file into wav format:

```{.liquidsoap include="liq/convert2wav.liq"}
```

It can be used to convert any file to a wav file by running a command such as

```
convert2wav test.mp3
```

which will produce a file `test.wav`. As you can see, the script reads the file
name as a commandline argument, plays it using `once(single(infile))` which is
put in a clock without synchronization, and finally outputs it to a file,
calling `shutdown` to stop the script when the whole file has been played and
the source becomes unavailable.

Of course, we could easily adapt this script in order to apply audio effects to
files (compression, volume normalization, etc), to merge a playlist into one
file, and so on. For instance, the following `merge-playlist` script will merge
a playlist of mp3 files into one mp3 file, without reencoding them:

```{.liquidsoap include="liq/merge-playlist.liq"}
```

It can be run with a commandline of the form

```
merge-playlist myplaylist output.mp3
```

### Dynamic sources

\index{source!dynamic}

Sources can be created dynamically in Liquidsoap: the number of source does not
have to be fixed in advance. For instance, the script

```{.liquidsoap include="liq/play-lists.liq" from=header}
```

will look at all the files in the `playlists/` directory, which are supposed to
be playlists, and, for each such file (we iterate over the list of files with
`list.iter`), will play it on a corresponding icecast mountpoint. The point here
is that the number of source is not fixed in advance as in most scripts: there
will be as many `playlist` and `output.icecast` operators as there are
playlists!

#### Creating sources during execution

Another point is that the creation of a source can be done at any point during
the execution, not necessarily at startup. For instance, as a variant of the
preceding script, we are going to register a telnet command `play p` which
starts playing a given playlist `p` and `stop p` which stops playing a given
playlist `p`, the playlist being located at `playlists/p`:

```{.liquidsoap include="liq/play-lists2.liq" from=header to=footer}
```

Here, we have two commands `play` and `stop` which are registered with
`server.register`. We maintain a list `sources` which contains pairs consisting
of the name of currently played playlists and the corresponding sources (this is
an association list): the `play` command, in addition to playing the requested
playlist, adds the pair `(pl, s)` to the list, where `pl` is the name of the
playlist and `s` is the source we created to play it. The `stop` command finds
the source to stop by looking for its name in the list with `list.assoc`,
removes it from the list with `list.assoc.remove` and then stops the source by
calling its `shutdown` method.

Two telnet commands can arrive at the same moment, on two different threads, and
both would then read `sources` and write it back, so one of the two updates
would be lost. This is why each of the two commands reads and writes `sources`
inside `atomic`\indexop{atomic}, which lets only one such section run at a time.
The `shutdown` call stays outside of the section, since a section should be
short and should not call source methods. We come back to all of this in
[there](#sec:shared-state).

As a general rule, any dynamically created source which is not used anymore
should be shut down using its `shutdown` method in order to avoid uselessly
wasting resources.

#### Even more dynamic sources

We have seen that we can dynamically create sources, but this cannot be used to
dynamically change the contents of sources which are already playing. This
behavior can be achieved by using `source.dynamic`\indexop{source.dynamic}: this operator creates a
source, which has a method `set` to change the source it is relaying, and can
thus be used to create a source which changes overtime. It can be thought of as
a suitable analogous of references for sources.

For instance, the `add` operator takes a fixed list of sources, but suppose that
the list of sources we want to add varies over time. We can program this with
`source.dynamic` where, each time the list changes, we use the `set` method to
update the dynamic source and enforce that it consists in `add` applied to the
updated list. For instance, the following script maintains a list `sine`
sources, to which we add some new elements from time to time, with random
parameters, by calling the function `new`:

```{.liquidsoap include="liq/bells.liq" from=header}
```

Should you try it, you should hear music which sounds like random bells
playing, sometimes interfering one with the other.

Of course, the above example is not something that you would usually have in a
radio, but this is the same mechanism which is used to implement the
`request.player` operator in the standard library. `source.dynamic` is also used
in the standard library to provide alternative implementation of basic
Liquidsoap operators, you should have a look at the file `native.liq` in order
to learn more about those.

<!--
### Synthesizers

TODO: midi, `synth.*`, etc.

- `drop_midi`
- `midi.chord`
- `midi.merge_all`
- `midi.remove`
- `midimeter`
-->
