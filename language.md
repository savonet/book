A programming language {#chap:language}
======================

Before getting into the more advanced radio setups which can be achieved with
Liquidsoap, we need to understand the language and the general concepts behind
it. If you are eager to start your radio, it might be a good idea to at least
skim though this chapter quickly at a first reading, and come back later to it
when a deeper knowledge about a specific point is required.

General features
----------------

Liquidsoap is a novel language which was designed from scratch. We present the
generic constructions, feature specifically related to streaming are illustrated
in [next chapter](#chap:workflow) and further detailed in [this
chapter](#chap:streaming).

### Typing

One of the main features of the language is that it is _typed_\index{type}. This means that
every expression belongs to some type which indicates what it is. For instance,
`"hello"` is a _string_ whereas `23` is an _integer_, and, when presenting a
construction of the language, we will always indicate the associated
type. Liquidsoap implements a _typechecking_ algorithm which ensures that
whenever a string is expected a string will actually be given, and similarly for
other types. This is done without running the program, so that it does not
depend on some dynamic tests, but is rather enforced by theoretical
considerations. Another distinguishing feature of this algorithm is that it also
performs _type inference_: you never actually have to write a type, those are
guessed automatically by Liquidsoap. This makes the language very safe, while
remaining very easy to use. For curious people reading French, the algorithm and
the associated theory are described in a publication [@baelde2008webradio].

Incidentally, apart from the usual type information which can be found in many
languages, Liquidsoap also uses typing to check the coherence of parameters
which are specific to streaming. For instance, the number of audio channels of
streams is also present in their type, and it ensures that operators always get
the right number of channels.

### Functional programming

The language is _functional_, which means that you can very easily define
functions, and that functions can be passed as arguments of other
functions. This might look like a crazy thing at first, but it is actually quite
common in some language communities (such as OCaml). It also might look quite
useless: why should we need such functions when describing webradios? You will
soon discover that it happens to be quite convenient in many places: for
handlers (we can specify the function which describes what to do when some event
occurs such as when a DJ connects to the radio), for transitions (we pass a
function which describes the shape we want for the transition) and so on.

### Streams

The unique feature of Liquidsoap is that it allows the manipulation of _sources_
which are functions which will generate streams. These streams typically consist
of stereo audio data, but we do not restrict to this: they can contain audio with
arbitrary number of channels, they can also contain an arbitrary number of video
channels, and also MIDI channels (there is limited support for sound synthesis).

### Execution model

When running a Liquidsoap program, the compiler goes through these five phases:

1. _lexical analysis_ and _parsing_: Liquidsoap ingests your program and ensures
   that its syntax follows the rules,
2. _type inference_ and _type checking_: Liquidsoap checks that your program
   does not contain basic errors and that types are correct,
3. _compilation_ of the program: this produces a new program which will generate
   the stream (a _stream generator_),
4. _instantiation_: the sources are created and checked to be infallible where
   required,
5. _execution_: we run the stream generator to actually produce audio.

The two last phases can be resumed by the following fact: Liquidsoap is a
_stream generator generator_, it generates stream generators (sic).

In order to illustrate this fact, consider the following script (don't worry if
you don't understand all the details for now, it uses concepts which will be
detailed below):

```{.liquidsoap include="liq/chord.liq" from=header}
```

Let us explain how this script should be thought of as a way of describing how
to generate a stream generator. In order to construct the stream generator,
Liquidsoap will execute the function `list.map`{.liquidsoap} which will produce
the list obtained by applying the function `note`{.liquidsoap} on each element
of the list and, in turn, this function will be replaced by its definition,
which consists of a `sine` generator. The execution of the script will act as if
Liquidsoap successively replaced the second line by

```{.liquidsoap}
s = add([note(0.), note(3.), note(7.)])
```

and then by

```{.liquidsoap}
s = add([sine(440. * pow(2., 0. / 12.)),
         sine(440. * pow(2., 3. / 12.)),
         sine(440. * pow(2., 7. / 12.))])
```

and finally by

```{.liquidsoap}
s = add([sine(440.), sine(523.25), sine(659.26)])
```

which is the actual stream generator. We see that running the script has
generated the three `sine` stream generators!

### Standard library

\index{standard library}

Although the core of Liquidsoap is written in OCaml, many of the functions of
Liquidsoap are written in the Liquidsoap language itself. Those are defined in
the `stdlib.liq` script, which is loaded by default and includes all the
libraries. You should not be frightened to have a look at the standard library,
it is often useful to better grasp the language, learn design patterns and
tricks, and add functionalities. Its location on your system is indicated in the
variable `configure.libdir` and can be obtained by typing

```
liquidsoap --check "print(configure.libdir)"
```

Writing scripts
---------------

### Choosing an editor

Scripts in Liquidsoap can be written in any text editor\index{editor}, but
things are more convenient if there is some specific support. There are modes which add such support for most major editors such as [VSCode](https://marketplace.visualstudio.com/items?itemName=savonet.vscode-liquidsoap), Emacs (provided with Liquidsoap), or vim. See [there](#sec:editors) for more details.

### Documentation of operators

When writing scripts you will often need details about a particular operator and
its arguments. We recall from [earlier](#sec:sound-sine) that the
documentation\index{documentation} of an operator `operator`, including its type
and a description of its arguments, can be obtained by typing

```
liquidsoap -h operator
```

This documentation is also available [on the
website](https://liquidsoap.info/doc-dev/reference.html).

### Interactive mode

In order to test the functions that will be introduced in this section, it can
be convenient to use the _interactive mode_\index{interactive mode} of
Liquidsoap which can be used to type small expressions and immediately see their
result. This interactive mode is rarely used in practice, but is useful to learn
the language and do small experiments. It can be started with

```
liquidsoap --interactive
```

It will display a "`#`", meaning it is waiting for expressions, which are
programs in the language. They have to be ended by "`;;`" in order to indicate
that Liquidsoap should evaluate them. For instance, if we type

```{.liquidsoap}
name = "Sam";;
```

it answers

```
name : string = "Sam"
```

which means that we have defined a variable `name` whose type is `string` and
whose value is `"Sam"`. It can be handy as a calculator:

```
2*3;;
```

results in

```
- : int = 6
```

("`-`" means that we did not define a variable, that the type of the expression
is `int` and that it evaluates to 6). Also, variables can be reused: if we type

```{.liquidsoap}
print("Hello #{name} and welcome!");;
```

it will answer

```
Hello Sam and welcome!
- : unit = ()
```

The command `print`{.liquidsoap} was evaluated and displays its argument and
then the result is shown, in the same format as above: `-` means that we did not
define a variable, the type of the result is `unit` and its value is `()`. The
meaning of these is detailed below. In the following, all examples starting by
`#` indicate that they are being entered in the interactive mode.

### Inferred types

Another useful feature is the `-i` option of Liquidsoap which displays the types
of variables in a file. For instance, if we have a file `test.liq` containing

```{.liquidsoap include="liq/interactive.liq" to=footer}
```

and we run

```
liquidsoap -i test.liq
```

it will display the types of all the variables, those of the standard library
first, ending with the types for `x` and `f`:

```
x     : float
f     : (int) -> int
```

meaning that `x` is a floating point number and `f` is a function taking an
integer as argument and returning an integer.

### Code comments

\index{comment}

The most common form of comment is the _single-line comment_: anything from a
`#` character to the end of the line is ignored by the interpreter:

```{.liquidsoap include="liq/comment-single.liq" from=header to=footer}
```

_Multi-line comments_ are delimited by `#<` and `>#` and can span multiple
lines. They also nest, making it easy to comment out blocks that already contain
comments:

```{.liquidsoap include="liq/comment-multiline.liq" from=header}
```

Basic values {#sec:basic-values}
------------

We begin by describing the values one usually manipulates in Liquidsoap.

### Integers and floats

The _integers_\index{integer}, such as `3` or `42`, are of type
`int`\indexop{int}. Depending on the current architecture of the
computer on which we are executing the script (32 or 64 bits, the latter being
the most common nowadays) they are stored on 31 or 63 bits. The minimal
(resp. maximal) representable integer can be obtained as the constant
`min_int`
(resp. `max_int`); typically, on a 64 bits
architecture, they range from -4611686018427387904 to 4611686018427387903.

The _floating point numbers_, such as `2.45`, are of type
`float`\indexop{float}, and are in double precision, meaning that
they are always stored on 64 bits. We always write a decimal point in them,
so that `3` and `3.` are not the same thing: `3` is an integer and `3.` is a
float. Liquidsoap is lenient about the dot. Whenever the typechecker already
knows that a float is expected and we write an integer, Liquidsoap converts the
integer to a float for us. For instance, the frequency argument of `sine` is a
float, and the script

```{.liquidsoap include="liq/sine.liq" to=footer}
```

is accepted: the `500` is read as `500.` and no error is raised. We call this
an _implicit
conversion_\index{implicit conversion}.

The implicit conversion applies only where Liquidsoap already expects a float.
When Liquidsoap has to guess the type from the values we wrote, the conversion
does not apply and the two kinds of numbers clash. The type of a conditional is
guessed this way, so the script

```{.liquidsoap include="liq/bad/floats.liq" to=footer}
```

is rejected with

```
At bad/floats.liq, line 1, char 25:
x = if true then 1. else 2 end

Error 5: this value has type
  float
but it should be a subtype of
  int (inferred at bad/floats.liq, line 1, char 17-19)
```

The error says that one branch is a float and the other one is an integer. The
same clash occurs in a list mixing integers and floats, such as `[1., 2,
3.]`{.liquidsoap}, and in a function returning a float in one case and an
integer in another. The fix consists in writing the decimal point everywhere:
"`2`" becomes "`2.`" (beware of the dot).

The usual arithmetic operations are available (`+`, `-`, `*`, `/`), and work for
both integers and floats. For floats, traditional arithmetic functions are
available such as `sqrt` (square root), `exp` (exponential), `sin` (sine), `cos`
(cosine) and so on. Random integers and floats can be generated with the
`random.int`\index{random} and `random.float` functions.

### Strings

Strings\index{string} are written between double or single quotes,
e.g. `"hello!"` or `'hello!'`, and are of type `string`.

The function to output strings on the standard output is `print`\indexop{print}, as
in

```{.liquidsoap include="liq/print-hello.liq" from=header}
```

Incidentally, this function can also be used to display values of any type, so
that

```{.liquidsoap include="liq/print-int.liq" from=header}
```

will display `5`, as expected. In practice, one rarely does use this functions,
which displays on the standard output, but rather the logging\index{log} functions
`log.critical`, `log.severe`, `log.important`, `log.info` and `log.debug` which
write strings of various importance in the logs, so that it is easier to keep
track of them: they are timestamped, they can easily be stored in files, etc.

In order to write the character "`"`" in a string, one cannot simply type "`"`"
since this is already used to indicate the boundaries of a string: this
character should be _escaped_\index{escaping}\index{string!escaping}, which
means that the character "`\`" should be typed first so that

```{.liquidsoap include="liq/string1.liq"}
```

will actually display "`My name is "Sam"!`". Other commonly used escaped
characters are "`\\`" for backslash and "`\n`" for new line. Alternatively, one
can use the single quote notation, so that previous example can also be written
as

```{.liquidsoap include="liq/string2.liq"}
```

This is most often used when testing JSON data which can contain many quotes or for
command line arguments when calling external scripts. The character "`\`" can also
be used at the end of the string to break long strings in scripts without
actually inserting newlines in the strings. For instance, the script

```{.liquidsoap include="liq/string3.liq"}
```

will actually print

```
His name is Romain.
```

Note that there is no line change between "is" and "Romain", and the indentation
before "Romain" is not shown either.

The concatenation of two strings is achieved by the infix operator "`^`", as in

```{.liquidsoap include="liq/string-concat.liq" from=header}
```

Instead of using concatenation, it is often rather convenient to use _string
interpolation_\index{string!interpolation}: in a string, `#{e}` is replaced by the string representation of
the result of the evaluation of the expression `e`:
<!--
\SM{there is another kind of string interpolation but I don't think that anybody ever used that in practice}
-->

```{.liquidsoap include="liq/interpolation-user.liq" from=header}
```

will print `The user admin has just logged.` or

```{.liquidsoap include="liq/interpolation-random.liq" from=header}
```

will print `The number 0.663455738438 is random.` (at least it did last time I
tried).

Any expression can be interpolated, including an expression which itself
contains a string. For instance, if `m` is a list of metadata, we can print the
title of the song with

```{.liquidsoap include="liq/interpolation-metadata.liq" from=header}
```

The quotes around `title` do not close the surrounding string: Liquidsoap reads
the expression between `#{` and `}` on its own.

#### Raw strings {#sec:raw-strings}

\index{string!raw}

Interpolation is convenient, but it can also be a trap. A string which contains
`#{`, backslashes or quotes for its own reasons, such as a shell command, a
regular expression or a piece of JavaScript, has to be escaped carefully, and an
interpolated string built from data we do not control can end up containing
something we did not intend, which matters when it is a command to be executed.
When a string should be taken verbatim, without any interpolation or escape
processing, you should use the _raw string_ syntax `{|...|}`\index{string!raw}:

```{.liquidsoap include="liq/raw-string.liq" from=header}
```

will print `no interpolation: #{expr} here`.

If the content itself contains `|}`, use a delimited form `{id|...|id}` where
`id` is any sequence of lowercase letters and underscores:

```{.liquidsoap include="liq/raw-string-delimited.liq" from=header}
```

will print `this |} is fine`. The opening `{id|` and closing `|id}` must use
the same `id`.

#### Escape sequences {#sec:escape-sequences}

\index{string!escape sequences}

Liquidsoap strings follow the most common lexical conventions from C, JavaScript,
and JSON. The following escape sequences are recognized:

------------- ------------------------------------------------------------------
`\a`          Alert (Beep, Bell)
`\b`          Backspace
`\e`          Escape character
`\f`          Formfeed, Page Break
`\n`          Newline (Line Feed)
`\r`          Carriage Return
`\t`          Horizontal Tab
`\v`          Vertical Tab
`\\`          Backslash
`\/`          Forward slash
`\'`          Single quotation mark
`\"`          Double quotation mark
`\nnn`        Byte with value _nnn_ in octal
`\xhh`        Byte with value _hh_ in hexadecimal
`\uhhhh`      UTF-8 code point _hhhh_ in hexadecimal
------------- ------------------------------------------------------------------

Note that `\nnn` is an _octal_ escape (as in C, Ruby, JavaScript and Python),
unlike OCaml where it is decimal. The function `string.quote`\indexop{string.quote}
returns a JSON-compatible quoted string.

The string representation of any value in Liquidsoap can be obtained using the
function `string`\indexop{string}, e.g. `string(5)`{.liquidsoap} is `"5"`. Some
other useful string-related function are

- `string.length`: compute the length of a string
  ```
  # string.length("abc");;
  - : int = 3
  ```
- `string.sub`: extract a substring
  ```
  # string.sub("hello world!", start=6, length=5);;
  - : string = "world"
  ```
- `string.split`\indexop{string.split}: split a string on a given character
  ```
  # string.split(separator=":", "a:42:hello");;
  - : [string] = ["a", "42", "hello"]
  ```
- `string.contains`: test whether a string contains (or begins or ends with) a
  particular substring,
- `string.quote`: quote a string following the JSON and JavaScript escaping
  rules,
- `process.quote`\indexop{process.quote}: escape the characters which are
  special for the shell (you should always use `process.quote` when inserting a
  string in a shell command, and never `string.quote`, which does not protect
  against the shell). Whenever possible, you should rather give the arguments
  of the program in the `args` argument of `process.run` and its variants,
  which runs the program without a shell, as explained in
  [there](#sec:shell-security).

#### Regular expressions {#sec:regexp}

\index{regular expression}

Since version 2.1.0, the recommended way to work with regular expressions is via
the `regexp` operator or the `r/.../` syntactic sugar. The `r/.../` form is
particularly convenient because backslashes do not need to be escaped:

```{.liquidsoap include="liq/regexp.liq" from=header to=footer}
```

The available flags are:

- `i`: case-insensitive match,
- `g`: substitute all matches, not just the first,
- `s`: `.` matches all characters including newlines,
- `m`: `^` and `$` match at newline boundaries, not only at string boundaries.

Regular expression objects expose the following methods:

- `test(s)`: returns `true` if `s` matches the expression,
- `exec(s)`: returns a list of matches of the form `[(index, match), ...]`, with
  named groups available as the `groups` field,
- `replace(fn, s)`: replace matched substrings of `s` using function `fn`,
- `split(s)`: split `s` on substrings matching the expression.

For example, we can test whether a string `fname` corresponds to an image file with

```{.liquidsoap include="liq/string.match.liq" from=header to=footer}
```

Named groups are also supported in `exec`:

```{.liquidsoap include="liq/regexp-groups.liq" from=header}
```

The older functions `string.match`\indexop{string.match} and
`string.replace`\indexop{string.replace} remain available for simple cases.

### Booleans

The _booleans_\index{boolean} are either `true`{.liquidsoap}\indexop{true} or
`false`{.liquidsoap}\indexop{false} and are of type `bool`\indexop{bool}. They can be combined
using the usual boolean operations

- `and`\indexop{and}: conjunction,
- `or`\indexop{or}: disjunction,
- `not`\indexop{not}: negation.

Booleans typically originate from comparison operators, which take two values
and return booleans:

- `==`\indexop{==}: compares for equality,
- `!=`\indexop{!=}: compares for inequality,
- `<=`: less than or equal,

and so on (`<`, `>=`, `>`). For instance, the following is a boolean expression:

```{.liquidsoap include="liq/boolean-expression.liq" from=header}
```

The time predicates such as `10h-15h` are also booleans, which are true or false
depending on the current time, see [there](#sec:time-predicates).

_Conditional branchings_\indexop{if} execute code depending on whether a condition is true
or not. For instance, the code

```{.liquidsoap include="liq/cond1.liq" from=header}
```

will print that the condition is satisfied when either `x` is between 1 and 12
or the current time is not between 10h and 15h. A conditional branching might
return a value, which is the last computed value in the chosen branch. For
instance,

```{.liquidsoap include="liq/cond2.liq" from=header to=footer}
```

will assign `"A"` or `"B"` to `y` depending on whether `x` is below 3 or
not. The two branches of a conditional should always have the same return type:

```{.liquidsoap include="liq/bad/cond.liq" to=footer}
```

will result in

```
At bad/cond.liq, line 1, char 28:
x = if 1 == 2 then "A" else 5 end

Error 5: this value has type
  int
but it should be a subtype of
  string (inferred at bad/cond.liq, line 1, char 19-22)
```

meaning that `5` is an integer but is expected to be a string because the first
branch returns a string, and the two branches should be of same nature. The
`else` branch is optional, in which case the `then` branch should be of type
`unit`:

```{.liquidsoap include="liq/cond-no-else.liq" from=header}
```

In the case where you want to perform a conditional branching in the
`else`{.liquidsoap} branch, the `elsif`{.liquidsoap} keyword should be used, as
in the following example, which assigns 0, 1, 2 or 3 to `s` depending on whether
`x` is `"a"`, `"b"`, `"c"` or something else:

```{.liquidsoap include="liq/elsif.liq" from=header to=footer}
```

This is equivalent (but shorter to write) to the following sequence of
imbricated conditional branchings:

```{.liquidsoap include="liq/elseif.liq" from=header to=footer}
```

Finally, we should mention that the notation `c?a:b` is also available as a
shorthand for `if c then a else b end`{.liquidsoap}, so that the expression

```{.liquidsoap include="liq/cond2.liq" from=header to=footer}
```

can be shortened to

```{.liquidsoap include="liq/cond3.liq" from=header to=footer}
```

(and people will think that you are a cool guy).

### Unit {#sec:unit}

Some functions, such as `print`, do not return a meaningful value: we are
interested in what they are doing (e.g. printing on the standard output) and not
in their result. However, since typing requires that everything returns
something of some type, there is a particular type for the return of such
functions: `unit`\indexop{unit}. Just as there are only two values in the booleans (`true` and
`false`), there is only one value in the unit type, which is written `()`. This
value can be thought of as the result of the expression saying "I'm done".

In _sequences_ of instructions, all the instructions but the last should be of
type unit. For instance, the following function is fine:

```{.liquidsoap include="liq/fun1.liq"}
```

This is a function printing "hello" and then returning 5, see
[below](#sec:functions) for details about functions. Sequences of instructions
are delimited by newlines, but can also be separated by `;` in order to have
them fit on one line, i.e., the above can equivalently be written

```{.liquidsoap include="liq/fun2.liq"}
```

However, the code

```{.liquidsoap include="liq/fun.liq"}
```

gives rise to the following warning

```
At fun.liq, line 2, char 2-5:
  3+5

Warning 3: This expression is returning a value that is ignored. Do you need to use its return value? If not, you can use the `ignore()` operator.
```

The reason is that this function is first computing the result of 3+5 and then
returning 2 without doing anything with the result of the addition, and the fact
that the type of `3+5` is not unit (it is `int`) allows to detect that. It is
often the sign of a mistake when one computes something without using it; if
however it is on purpose, you should use the `ignore` function to explicitly
ignore the result:

```{.liquidsoap include="liq/fun3.liq"}
```

### Lists

Some more elaborate values can be constructed by combining the previous ones. A
first kind is _lists_\index{list} which are finite sequences of values, being all of the
same type. They are constructed by square bracketing the sequence whose elements
are separated by commas. For instance, the list

```{.liquidsoap include="liq/list-of-integers.liq" from=header}
```

is a list of three integers (1, 4 and 5), and its type is `[int]`, and the type
of `["A", "B"]`{.liquidsoap} would obviously be `[string]`. Note that a list can
be empty: `[]`. The function `list.hd` returns the _head_ of the list, that is its
first element:

```
# list.hd([1, 4, 5]);;
- : int = 1
```

This function also takes an optional argument `default` which is the value which
is returned on the empty list, which does not have a first element:

```
# list.hd(default=0, []);;
- : int = 0
```

Similarly, the `list.tl` function returns the _tail_ of the list, i.e. the list
without its first element (by convention, the tail of the empty list is the
empty list). Other useful functions are

- `list.add`: add an element at the top of the list
  ```
  # list.add(5, [1, 3]);;
  - : [int] = [5, 1, 3]
  ```
- `list.length`: compute the length of a list
  ```
  # list.length([5, 1, 3]);;
  - : int = 3
  ```
- `list.mem`: check whether an element belongs to a list
  ```
  # list.mem(2, [1, 2, 3]);;
  - : bool = true
  ```
- `list.map`: apply a function to all the elements of a list
  ```
  # list.map(fun(n) -> 2*n, [1, 3, 5]);;
  - : [int] = [2, 6, 10]
  ```
- `list.iter`: execute a function on all the elements of a list
  ```
  # list.iter(fun(n) -> print(newline=false, n), [1, 3, 5]);;
  135- : unit = ()
  ```
- `list.nth`: return the n-th element of a list
  ```
  # list.nth([5, 1, 3], 2);;
  - : int = 3
  ```
  (note that the first element is the one at index n=0).
  
- `list.append`: construct a list by taking the elements of the first list and
  then those of the second list
  ```
  # list.append([1, 3], [2, 4, 5]);;
  - : [int] = [1, 3, 2, 4, 5]
  ```

Elements of a list can also be extracted using _splat_ patterns\index{list!splat} with `let`:

```
let [x, _, z, ...t] = [1, 2, 3, 4]
# x = 1, z = 3, t = [4]
```

Here, `_` ignores a value, and `...t` captures all remaining elements as a list.
Lists can similarly be constructed using spreads:

```{.liquidsoap include="liq/list-spread.liq" from=header to=footer}
```
  
### Tuples

Another construction present in Liquidsoap is _tuples_\index{tuple} of values, which are
finite sequences of values which, contrarily to lists, might have different
types. For instance,

```{.liquidsoap}
(3, 4.2, "hello")
```

is a triple (a tuple with three elements) of type

```
int * float * string
```

which indicate that the first element is an integer, the second a float and the
third a string. In particular, a _pair_\index{pair} is a tuple with two elements. For those,
the first and second element can be retrieved with the functions `fst`\indexop{fst} and
`snd`\indexop{snd}:

```
# p = (3, "a");;
p : int * string = (3, "a")
# fst(p);;
- : int = 3
# snd(p);;
- : string = "a"
```

For general tuples, there is a special syntax in order to access
their elements. For instance, if `t` is the above tuple `(3, 4.2,
"hello")`{.liquidsoap}, we can write

```{.liquidsoap include="liq/tuple-let.liq" from=header to=footer}
```

which will assign the first element to the variable `n`, the second element to
the variable `x` and the third element to the variable `s`:

```
# t = (3, 4.2, "hello");;
t : int * float * string = (3, 4.2, "hello")
# let (n, x, s) = t;;
(n, x, s) : int * float * string = (3, 4.2, "hello")
# n;;
- : int = 3
# x;;
- : float = 4.2
# s;;
- : string = "hello"
```

### Association lists {#sec:association-list}

A quite useful combination of the two previous data structures is _association
lists_\index{association list}\index{list!association}, which are lists of pairs. Those can be thought of as some kind of
dictionary: each pair is an entry whose first component is its key and second
component is its value. These are the way metadata\index{metadata} are represented for instance:
they are lists of pairs of strings, the first string being the name of the
metadata, and the second its value. For instance, a metadata would be the
association list

```{.liquidsoap include="liq/assoc-metadata.liq" from=header to=footer}
```

indicating that the artist of the song is "Frank Sinatra" and the title is "Fly
me to the moon". For such an association list, one can obtain the value
associated to a given key using the `list.assoc` function:

```{.liquidsoap include="liq/list.assoc.liq" from=header}
```

will return `"Fly me to the moon"`, i.e. the value associated to
`"title"`. Since this is so useful, we have a special notation for the above
function, and it is equivalent to write

```{.liquidsoap include="liq/assoc-brackets.liq" from=header}
```

to obtain the `"title"` metadata. Other useful functions are

- `list.assoc.mem`: determine whether there is an entry with a given key,
- `list.assoc.remove`: remove the first entry with given key.

Apart from metadata, association lists are also used to store http headers
(e.g. in `http.get`).

In passing, you should note the importance of parenthesis when defining
pairs. For instance

```{.liquidsoap include="liq/list-of-strings.liq" from=header}
```

is a list of strings, whereas

```{.liquidsoap include="liq/list-of-pairs.liq" from=header}
```

is a list of pairs of strings, i.e. an association list.

Programming primitives
----------------------

### Variables

We have already seen many examples of uses of _variables_\index{variable}: we use

```
x = e
```

in order to assign the result of evaluating an expression `e` to a
variable `x`, which can later on be referred to as `x`. Variables can be masked:
we can define two variables with the same name, and at any point in the program the
last defined value for the variable is used:

```{.liquidsoap include="liq/masking.liq"}
```

will print `3` and `5`. Contrarily to most languages, the value for a variable
cannot be changed (unless we explicitly require this by using references, see
below), so the above program does not modify the value of `n`, it is simply that
a new `n` is defined.

Masking a variable of our own, as we just did with `n`, is perfectly fine.
Masking a variable which the standard library has already defined is generally a
mistake, because the rest of the script can no longer reach the original
function. Liquidsoap warns us when this happens. For instance, the standard
library defines `time`\indexop{time}, so that the script

```{.liquidsoap include="liq/masking-time.liq"}
```

prints `3` and also displays

```
At masking-time.liq, line 1, char 0-8:
time = 3

Warning 6: Top-level variable time is overridden!
```

The warning speaks of a _top-level variable_\index{variable!top-level} because
the masked name comes from the top level of the standard library. The place
where we mask the name does not matter: a local variable or a function argument
named `time` produces the same warning. Liquidsoap issues the warning once per
name, and never for the names we defined ourselves.

There is an alternative syntax for declaring variables which is\indexop{def}

```
def x =
  e
end
```

It has the advantage that the expression `e` can spread over multiple lines and
thus consist of multiple expressions, in which case the value of the last one
will be assigned to `x`, see also [next section](#sec:functions). This is
particularly useful to use local variables when defining a value. For instance,
we can assign to `x` the square of sin(2) by

```{.liquidsoap include="liq/def1.liq" to=footer}
```

Note that we first compute sin(2) in a variable `y` and then multiply `y` by
itself, which avoids computing sin(2) twice. Also, the variable `y` is _local_:
it is defined only until the next `end`, so that

```{.liquidsoap include="liq/def2.liq" to=footer}
```

will print `5`: outside the definition of `x`, the definition of `y` one on the
first line is not affected by the local redefinition.

When we define a variable, it is generally to use its value: otherwise, why
bothering defining it? For this reason, Liquidsoap issues a warning when an
_unused_ variable\index{variable!unused} is found, since it is likely to be a bug. For instance, on

```{.liquidsoap include="liq/unused.liq"}
```

Liquidsoap will output

```
At unused.liq, line 1, char 0-9:
n = 2 + 2

Warning 4: Unused variable n
```

If this situation is really wanted, you should use `ignore`\indexop{ignore} in order to fake a
use of the variable `n` by writing

```{.liquidsoap include="liq/ignore.liq" from=header}
```

Another possibility is to assign the special variable `_`\indexop{\_}, whose purpose is to
store results which are not going to be used afterwards:

```{.liquidsoap include="liq/underscore.liq" from=header}
```

### References {#sec:references}

As indicated above, by default, the value of a variable cannot be
changed. However, one can use a _reference_\index{reference} in order to be able to do this.
Those can be seen as memory cells, containing values of a given fixed type,
which can be modified during the execution of the program. They are created with
the `ref`\indexop{ref} function, with the initial value of the cell as argument. For instance,

```{.liquidsoap include="liq/ref1.liq" to=footer}
```

declares that `r` is a reference which contains `5` as initial value. Since `5`
is an integer (of type `int`), the type of the reference `r` will be

```
(() -> int).{exchange : (int) -> int, set : (int) -> unit}
```

It might be difficult for you to read right now (the syntax for curly brackets
will be explained in [functions' section](#sec:functions) and [records'
section](#sec:records) below), but all you need to know is that it indicates
that, on such a reference, three operations are available:

- one can obtain the value of the reference `r` by writing `r()`, for instance

  ```liquidsoap
  x = r() + 4
  ```
  
  declares the variable `x` as being 9 (which is 5+4),
  
- one can change the value of the reference by using the `:=`\indexop{:=}
  keyword, e.g.

  ```liquidsoap
  r := 2
  ```
  
  will assign the value 2 to `r`.

- one can replace the value of the reference and read the previous one in a
  single step, with the method `exchange`\indexop{exchange}, e.g.

  ```{.liquidsoap include="liq/ref-exchange.liq" from=header to=footer}
  ```

  will assign the value 7 to `r` and give to `old` the value `r` had before.
  A single step matters when several threads write the same reference, see
  [there](#sec:shared-state).

The behavior of references can be illustrated by the following simple
interactive session:

```
# r = ref(5);;
r : (() -> int).{exchange : (int) -> int, set : (int) -> unit} =
  fun () -> (builtin).{exchange=fun (_) -> (builtin), set=fun (_) -> (builtin)}
# r();;
- : int = 5
# r := 2;;
- : unit = ()
# r();;
- : int = 2
# r.exchange(7);;
- : int = 2
# r();;
- : int = 7
```

Note that the type of a reference is fixed: once `r` is declared to be a
reference to an integer, as above, one can only put integers into it, so that
the script

```{.liquidsoap include="liq/bad/ref.liq"}
```

will raise the error

```
At bad/ref.liq, line 2, char 5-12:
r := "hello"

Error 5: this value has type
  string
but it should be a subtype of
  int (inferred at bad/ref.liq, line 1, char 8)
```

which can be explained as follows. On the first line, the declaration `r =
ref(5)`{.liquidsoap} implies that `r` is a reference to an `int` since it
initially contains `5` which is an integer. However, on the second line, we try
to assign a string to `r`, which would only be possible if `r` was a reference
to a string.

### Loops

The usual looping\index{loop} constructions are available in Liquidsoap. The `for`\indexop{for} loop
repeatedly executes a portion of code with an integer variable varying between
two bounds, being increased by one each time. For instance, the following code
will print the integers `1`, `2`, `3`, `4` and `5`, which are the values
successively taken by the variable `i`:

```{.liquidsoap include="liq/for-print.liq"}
```

In practice, such loops could be used to add a bunch of numbered files
(e.g. `music1.mp3`, `music2.mp3`, `music3.mp3`, etc.) in a request queue for
instance.

The `while`\indexop{while} loop repeatedly executes a portion of code, as long a condition is
satisfied. For instance, the following code doubles the contents of the
reference `n` as long as its value is below `10`:

```{.liquidsoap include="liq/while-sum.liq"}
```

The variable `n` will thus successively take the values `1`, `2`, `4`, `8` and
`16`, at which point the looping condition `n() < 10` is not satisfied anymore
and the loop is exited. The printed value is thus `16`.

Functions {#sec:functions}
---------

Liquidsoap is built around the notion of function\index{function}: most operations are performed
by those. For some reason, we sometimes call _operators_\index{operator} the functions acting on
sources. Liquidsoap includes a standard library which consists of functions
defined in the Liquidsoap language, including fairly complex operators such as
`playlist` which plays a playlist or `crossfade` which takes care of fading
between songs.

### Basics

A function is a construction which takes a bunch of arguments and produces a
result. For instance, we can define a function `f` taking two integer arguments,
prints the first and returns the result of adding twice the first to the second:\indexop{def}

```{.liquidsoap include="liq/fun4.liq"}
```

This function can also be written on one line if we use semicolons (`;`) to
separate the instructions instead of changing line:

```{.liquidsoap include="liq/fun5.liq"}
```

The type of this function is

```
(int, int) -> int
```

The arrow `->`\indexop{->} means that it is a function, on the left are the types of the
arguments (here, two arguments of type `int`) and on the right is the type of
the returned value of the function (here, `int`). In order to use this function,
we have to apply it to arguments, as in

```
f (3, 4)
```

This will trigger the evaluation of the function, where the argument `x`
(resp. `y`) is replaced by `3` (resp. `4`), i.e., it will print `3` and return
the evaluation of `2*3+4`, which is `10`. Of course, generally, there is no
reason why all arguments and the result should have the same type as in the
above example, for instance:

```
# def f(s, x) = string.length(s) + int_of_float(x) end;;
f : (string, float) -> int = fun (s, x) -> ...
```

As explained earlier, declarations of variables made inside the definition of a
function are _local_: they are only valid within this definition (i.e., until
the next `end`). For instance, in the definition

```{.liquidsoap include="liq/fun6.liq"}
```

the variable `y` is not available after the definition.

### Handlers

A typical use of functions in Liquidsoap is for _handlers_\index{handler}, which are functions
to be called when a particular event occurs, specifying the actions to be taken
when it occurs. A source carries a method for each event it can report, and we
register a handler by calling that method (methods are detailed in [records'
section](#sec:records) below). For instance, the method
`on_metadata`\indexop{on\_metadata} registers a handler to be called when
metadata occurs in the stream. Its type is

```
(synchronous : bool, (([string * string]) -> unit)) -> {release : () -> unit}
```

and it thus takes two arguments:

- `synchronous`, a boolean, which has no default value: we always give it. With
  `synchronous=true`, the handler runs in the streaming thread and should return
  quickly. With `synchronous=false`, the handler runs as a separate task and can
  take its time,
- the handler, which is a function of type

  ```
  ([string * string]) -> unit
  ```

  which takes as argument an association list (of type `[string * string]`)
  encoding the metadata and returns nothing meaningful (`unit`).

The result of the registration is a record with one method, `release`\indexop{release}:
calling `release()`{.liquidsoap} unregisters the handler. A script which
registers a handler once and keeps it forever can ignore that record.

When some metadata occur in the source, the handler is called with the metadata
as argument. For instance, we can print the title of every song being played on
our radio (a source named `radio`) with

```{.liquidsoap include="liq/on_meta1.liq" from=header to=footer}
```

The handler is here the function `handle_metadata`, which prints the field
associated to `"title"` in the association list given in the argument `m`.
Printing a line is quick, so we register it with `synchronous=true`.

The other events of a source are watched in the same way, with the methods
`on_track` (a new track is played), `on_position` (a given position in the
current track is reached) and `on_shutdown` (the source stops). Some operators
add events of their own: `blank.detect` provides the methods `on_blank` and
`on_noise`, which call ours when a source has been streaming blank for some
period of time, and when it starts streaming sound again. Finally, the functions
`on_start` and `on_shutdown` call ours when Liquidsoap is starting or stopping.

Many other operators also take more specific handlers as arguments. For
instance, the operator `input.harbor`, which allows users to connect to a
Liquidsoap instance and send streams, has `on_connect` and `on_disconnect`
methods which allow the registration of handlers for the connection and
disconnection of users.

### Anonymous functions

For concision in scripts, it is possible define a function\indexop{fun}\indexop{->} without giving it a
name, using the syntax

```
fun (x) -> ...
```

This is called an _anonymous function_\index{function!anonymous}, and it is typically used in order to
specify short handlers in arguments. For instance, the above example for
printing the title in metadatas could equivalently be rewritten as

```{.liquidsoap include="liq/on_meta2.liq" from=header to=footer}
```

where we define the function directly in the argument.

As a side note, this means that a definition of a function of the form

```
def f(x) =
  ...
end
```

could equivalently be written

```
f = fun (x) -> ...
```

<!--
Also, of course, the `fun`{.liquidsoap} syntax also supports labeled arguments
and default values as expected.
-->

When using this syntax, on the right hand of `->` Liquidsoap expects exactly one
expression. If you intend to use multiple ones (for instance, in order to
perform a sequence of actions), you can use the `begin ... end`{.liquidsoap}\indexop{begin}
syntax, which allows grouping multiple expressions as one. For instance,

```{.liquidsoap include="liq/on_meta3.liq" from=header to=footer}
```

<!--
#### Anonymous function with no arguments

You will see that it is quite common to use anonymous functions with no
arguments. For this reason, we have introduced a special convenient syntax for
those and allow writing

```
{...}
```

instead of

```
fun () -> ...
```
-->

### Labeled arguments

\index{argument!labeled}

A function can have an arbitrary number of arguments, and when there are many of them it
becomes difficult to keep track of their order and their order matter! For
instance, the following function computes the sample rate given a number of
samples in a given period of time:

```{.liquidsoap include="liq/samplerate1.liq" to=footer}
```

which is of type

```
(float, float) -> float
```

For instance, if you have 110250 samples over 2.5 seconds the samplerate will be
`samplerate(110250., 2.5)`{.liquidsoap} which is 44100. However, if you mix the
order of the arguments and type `samplerate(2.5, 110250.)`{.liquidsoap}, you
will get quite a different result (2.27×10^-5^) and this will not be detected by
the typing system because both arguments have the same type. Fortunately, we can
give _labels_ to arguments in order to prevent this, which forces explicitly
naming the arguments. This is indicated by prefixing the arguments with a tilde
"`~`":

```{.liquidsoap include="liq/samplerate2.liq" to=footer}
```

The labels will be indicated as follows in the type:

```
(samples : float, duration : float) -> float
```

Namely, in the above type, we read that the argument labeled `samples` is a
float and similarly for the one labeled `duration`. For those arguments, we have
to give the name of the argument when calling the function:

```{.liquidsoap include="liq/samplerate-labeled-call.liq" from=header-a to=footer-a}
```

The nice byproduct is that the order of the arguments does not matter anymore, the
following will give the same result:

```{.liquidsoap include="liq/samplerate-labeled-call.liq" from=header-b}
```
Of course, a function can have both labeled and non-labeled arguments.

### Optional arguments

Another useful feature is that we can give _default values_ to arguments, which
thus become _optional_\index{argument!optional}: if, when calling the function, a value is not specified
for such arguments, the default value will be used. For instance, if for some
reason we tend to generally measure samples over a period of 2.5 seconds, we can
make this become the value for the `duration` parameter:

```{.liquidsoap include="liq/samplerate3.liq" to=footer}
```

In this way, if we do not specify a value for the duration, its value will
implicitly be assumed to be 2.5, so that the expression:

```{.liquidsoap include="liq/samplerate-optional-call.liq" from=header-a to=footer-a}
```

will still evaluate to 44100. Of course, if we want to use another value for the
duration, we can still specify it, in which case the default value will be
ignored:

```{.liquidsoap include="liq/samplerate-optional-call.liq" from=header-b}
```

The presence of an optional argument is indicated in the type by prefixing the
corresponding label with "`?`"\indexop{?}, so that the type of the above function is

```
(samples : float, ?duration : float) -> float
```

Unlabeled arguments can have a default value too, and they become optional in
the same way. For instance,

```
# def f(x=3) = x + 1 end;;
f : (?int) -> int = fun (x=3) -> ...
```

defines a function which we can call as `f()`{.liquidsoap}, giving 4, or as
`f(7)`{.liquidsoap}, giving 8. The "`?`" in front of `int` marks the unlabeled
argument as optional.

Two more conveniences are available on labeled arguments. We can write the type
of an argument next to it, which is handy when the inferred type is not the one
we had in mind. We can also give the argument a label which differs from the
name we use inside the function, by writing the label, a colon, then the name:

```
# def g(~request:r, ~(count:int)=1) = r ^ string(count) end;;
g : (request : string, ?count : int) -> string =
  fun (~request=r, ~count=1) -> ...
```

The caller passes `request` and `count`, and the body of `g` reads `r` and
`count`. Renaming the label is useful when the natural label is already the name
of something else, such as the `request` module of the standard
library.

#### Actual examples

As a more concrete example of labeled arguments, we can see that the type of the
operator `output.youtube.live.rtmp`\indexop{output.youtube.live.rtmp}, which
outputs a video stream to YouTube\index{YouTube}, is

```
(?id : string?, ?fallible : bool, ?start : bool, ?url : string,
 key : string, encoder : format('a), source('a)) -> unit
```

Even if we have not read the documentation of this function, we can still guess
what it is doing:

- there are 4 optional arguments that we should be able to ignore because they
  have reasonable default values (although we can guess the use of most of them
  from the label, e.g. `url` should be the address we send the stream to),
- there is 1 mandatory argument which is labeled `key` of type `string`: it must
  be the secret key we need in order to broadcast on our YouTube account,
- there is 1 mandatory argument which is labeled `encoder`, of type
  `format('a)`: it says in which format we want to encode the stream, see [a
  next section](#sec:encoders),
- there is 1 mandatory argument, unlabeled, of type `source('a)`: this is
  clearly the source that we are going to broadcast to YouTube (the type
  `source` is detailed in [a next section](#sec:source-type)),
- the result is of type `unit`: an output consumes a source and gives back
  nothing that we could plug into another operator.

As we can see the types and labels of arguments already provide us with much
information about the functions and prevent many mistakes.

If you want a more full-fledged example, have a look at the type of
`output.icecast`:

```
(?id : string?, ?chunked : bool, ?connection_timeout : float,
 ?description : string?, ?dumpfile : string?, ?encoding : string?,
 ?fallible : bool, ?format : string, ?genre : string?,
 ?headers : [string * string], ?host : string, ?icy_metadata : [string],
 ?icy_song : (([string * string]) -> string?), ?method : string,
 mount : string, ?name : string?, ?password : string, ?port : int,
 ?prefer_address : string?, ?public : bool, ?register_telnet : bool,
 ?send_icy_metadata : bool?, ?send_last_metadata_on_connect : bool,
 ?start : bool, ?timeout : float, ?transport : http_transport,
 ?url : string?, ?user : string?, format('a), source('a)) -> unit
```

The function has 30 arguments and 27 of them are optional, so that it stays
usable: a typical call gives `mount`, the encoder and the source, and leaves
the rest alone. In passing, we recognize some of the concepts introduced
earlier: the headers (`headers` parameter) are coded as an association list,
the `icy_song` parameter takes a function which builds a string from the
metadata, and several parameters are nullable, such as `name` of type
`string?`.

### Polymorphism

Some functions can operate on values of many possible types. For instance, the
function `list.tl`\indexop{list.tl}, which returns the tail of the list (the list without its
first element), works on lists of integers so that it can have the type

```
([int]) -> [int]
```

but it also works on lists of strings so that it can also have the type

```
([string]) -> [string]
```

and so on. In fact, this would work for any type, which is why in Liquidsoap the
function `list.tl` is actually given the type

```
(['a]) -> ['a]
```

which means: "for whichever type you replace `'a` with, the resulting type is a
valid type for the function". Such a function is called _polymorphic_\index{polymorphism}, in the
sense that it can be given multiple types: here, `'a` is not a type but rather a
"meta-type" (the proper terminology is a _type variable_) which can be replaced
by any regular type. Similarly, the empty list `[]` is of type `['a]`: it is a
valid list of whatever type. More interestingly, the function `fst` which returns the
first element of a pair has the type

```
('a * 'b) -> 'a
```

which means that it takes as argument a pair of a something (`'a`) and a
something else (`'b`) and returns a something (`'a`). For instance, the type

```
(string * int) -> string
```

is valid for `fst`. In general, a type can involve an arbitrary number of type
variables which are labeled `'a`, `'b`, `'c` and so on.

#### Constraints

In Liquidsoap, some type variables can also be constrained so that they cannot
be replaced by any type, but only specific types. A typical example is the
multiplication function `*`, which operates on both integers and floats, and can therefore
be given both the types

```
(int, int) -> int
```

and

```
(float, float) -> float
```

but not the type

```
(string, string) -> string
```

If you have a look at the type of `*` in Liquidsoap, it is

```
('a, 'a) -> 'a where 'a is a number type
```

which means that it has type `('a, 'a) -> 'a` where `'a` can only be replaced by
a type that represents a number (i.e., `int` or `float`). Similarly, the
comparison function `<=` has type

```
('a, 'a) -> bool where 'a is an orderable type
```

which means that it has the type `('a, 'a) -> bool` for any type `'a` on which
there is a canonical order (which is the case of all usual types, excepting for
function types and source types).

### Getters {#sec:getters}

We often want to be able to dynamically modify some parameters in a script. For
instance, consider the operator `amplify`\indexop{amplify}, which takes a float and an audio
source and returns the audio amplified by the given volume factor: we can expect
its type to be

```
(float, source('a)) -> source('a)
```

so that we can use it to have a radio consisting of a microphone input amplified
by a factor 1.2 by

```{.liquidsoap include="liq/amplify-mic.liq" from=header to=footer}
```

In the above example, the volume 1.2 was supposedly chosen because the sound
delivered by the microphone is not loud enough, but this loudness can vary from
time to time, depending on the speaker for instance, and we would like to be
able to dynamically update it. The problem with the current operator is that the
volume is of type `float` and a float cannot change over time: it has a fixed
value.

In order for the volume to have the possibility to vary over time, instead of
having a `float` argument for `amplify`, we have decided to have instead an
argument of type

```
() -> float
```

This is a function which takes no argument and returns a float (remember that a
function can take an arbitrary number of arguments, which includes zero arguments). It is
very close to a float excepting that each time it is called the returned value
can change: we now have the possibility of having something like a float which
varies over time. We like to call such a function a _float getter_\index{getter}, since it can
be seen as some kind of object on which the only operation we can perform is get
the value. For instance, we can define a float getter by

```{.liquidsoap include="liq/getter.liq"}
```

Each time we call `f`, by writing `f()` in our script, the resulting float
will be increased by one compared to the previous one: if we try it in an
interactive session, we obtain

```
# f();;
- : float = 1.0
# f();;
- : float = 2.0
# f();;
- : float = 3.0
```

Since defining such arguments often involves expressions of the form

```
fun () -> e
```

which is somewhat heavy, we have introduced the alternative syntax

```
{e}
```

for it. It can be thought of as a variant of the expression `e` which will be
evaluated each time it is used instead of being evaluated once. Its use is
illustrated below.

Finally, we should mention an important fact. Since the value of a reference `r`
can be queried by writing `r()`, any reference can be considered as a getter:
this is the function which, when queried, will return the contents of the
reference!

#### Variations on a volume

The type of `amplify` is thus actually

```
(() -> float, source('a)) -> source('a)
```

and the operator will regularly call the volume function in order to have the
current value for the volume before applying it. To be precise, it is actually
called before each frame, which means roughly every 0.02 second. Let's see how
we can use this in scripts. We can, of course, still apply a constant factor
with

```{.liquidsoap include="liq/amplify-volume.liq" from=header-a to=footer-a}
```

or, using anonymous functions,

```{.liquidsoap include="liq/amplify-volume.liq" from=header-b to=footer-b}
```

which we generally write, using the alternative syntax,

```{.liquidsoap include="liq/amplify-volume.liq" from=header-c to=footer-c}
```

More interestingly, we can use the value of a float reference `v` for
amplification:

```{.liquidsoap include="liq/amplify-volume.liq" from=header-d to=footer-d}
```

when the value of the reference gets changed, the amplification will get changed
too. Moreover, since any reference can be considered as a getter, as mentioned
above, this can be written in an even simpler way:

```{.liquidsoap include="liq/amplify-volume.liq" from=header-e to=footer-e}
```

However, we need to use the above syntax if we want to manipulate the value of
the reference. For instance,

```{.liquidsoap include="liq/amplify-volume.liq" from=header-f to=footer-f}
```

will amplify by twice the value of `v`.

In practice, float getters are often created using `interactive.float`\index{interactive variable}\index{variable!interactive} which
creates a float value which can be modified on the telnet server (this is an
internal server provided by Liquidsoap on which other applications can connect
to interact with it, as detailed in [a later section](#sec:telnet)), or
`osc.float` which reads a float value from an external controller using the OSC
library. For instance, with the script

```{.liquidsoap include="liq/interactive-float1.liq" from=header to=footer}
```

the volume can be modified by issuing the telnet command

```
var.set volume = 0.5
```

You should remember that getters are regular functions. For instance, if we
expect that the volume on telnet to be expressed in decibels, we can convert it
to an actual amplification coefficient as follows:

```{.liquidsoap include="liq/interactive-float2.liq" from=header to=footer}
```

<!--
There are some useful functions in Liquidsoap in order to create getters. The
first one is `ref.getter`, whose type is

```
(ref('a)) -> () -> 'a
```

and creates a 
-->

As a more elaborate variation on this, let's program a fade in: the volume
progressively increases from 0 to 1 in `fade_duration` seconds (here, 5
seconds). We recall that the volume function will be called before each frame,
which is a buffer whose duration is called here `frame_duration` and can be
obtained by querying the appropriate configuration parameter: in order to have
the volume raise from 0 to 1, we should increase it by `frame_duration /
fade_duration` at each call. If you execute the following script, you should
thus hear a sine which is getting louder and louder during the 5 first seconds:

```{.liquidsoap include="liq/getter-fade-in.liq" from=header}
```

Of course, this is for educational purposes only, and the actual way one would
usually perform a fade in Liquidsoap is detailed in [an ulterior
section](#sec:transitions).

Let us give another advanced example, which uses many of the above
constructions. The standard library defines a function
`metadata.getter.float`\index{metadata!getter}, whose type is

```
(float, string, source('a)) -> () -> float
```

We have simplified the type here: Liquidsoap prints a more general one, because
the function accepts any value carrying an `on_metadata` method, not only a
source. The function creates a float getter with given initial value (the first
argument), which can be updated by reading a given metadata (the second
argument) on a given source (the third argument). Its code is

```{.liquidsoap include="liq/metadata-getter.liq"}
```

You can see that it creates a reference `x`, which contains the current value,
and registers a handler for metadata, which updates the value when the metadata
is present, i.e. `m[name]` is different from the empty string `""`, which is
the default value. Given a `radio` source which contains metadata labeled
"`liq_amplify`", we can actually change the volume of the source according to the
metadata with

```{.liquidsoap include="liq/metadata-getter-ex.liq" from=header to=footer}
```

<!--
If you are still afraid of the above code, you should be pleased to know that
the `amplify` operator is actually doing this by default (and the name of the
metadata can be changed with the optional parameter `override` that we have not
mentioned up to now).
-->

#### Constant or function

Finally, in order to simplify things a bit, you will see that the type of
amplify is actually

```
({float}, source('a)) -> source('a)
```

where the type `{float}` means that both `float` and `() -> float` are accepted,
so that you can still write constant floats where float getters are
expected. What we actually call a _getter_ is generally an element of such a
type, which is either a constant or a function with no argument.

In order to work with such types, the standard library often uses the following
functions:

- `getter`, of type `({'a}) -> {'a}`, creates a getter,
- `getter.get`, of type `({'a}) -> 'a`, retrieves the current value of a getter,
- `getter.function`, of type `({'a}) -> () -> 'a`, creates a function from a
  getter.

The notation `{float}` belongs to the types Liquidsoap prints. When we write a
type ourselves, in order to annotate an argument for instance, we spell the same
type `getter(float)`\indexop{getter}, because the curly brackets are already
taken by the shorthand for functions with no argument:

```{.liquidsoap include="liq/getter-annotation.liq" from=header to=footer}
```

Our function `double` now accepts both `double(1.5)`{.liquidsoap} and
`double({1.5})`{.liquidsoap}.

### Recursive functions

Liquidsoap supports functions which are _recursive_\index{recursive function}\index{function!recursive}, i.e., that can call
themselves. For instance, in mathematics, the factorial\index{factorial} function on natural
numbers is defined as fact(n)=1×2×3×...×n, but it can also be defined
recursively as the function such that fact(0)=1 and fact(n)=n×fact(n-1) when
n>0: you can easily check by hand that the two functions agree on small values
of n (and prove that they agree on all values of n). This last formulation has
the advantage of immediately translating to the following implementation of
factorial:

```{.liquidsoap include="liq/fact.liq"}
```

for which you can check that `fact(5)` gives 120, the expected result. As
another example, the `list.length` function, which computes the length of a
list, can be programmed in the following way in Liquidsoap:

```{.liquidsoap include="liq/list.length.liq"}
```

We do not detail much further this trait since it is unlikely to be used for
radios, but you can see a few occurrences of it in the standard library.

<!---
\TODO{give the example of some functions on lists instead of loops which are not implemented like this anymore} Of course
you are not here to compute factorials, but recursive functions are most useful
to implement what you would implement using _for_ or _while_ loops in
traditional languages: this is why those constructions are not available as
primitive constructions in Liquidsoap. For instance, the for loop is implemented
in the standard library as

```{.liquidsoap include="liq/for-loop.liq" to=footer-a}
```

This function successively calls the function `f` given as last argument, with
integers ranging from `first` to `last`. It thus implements, what you would
write as

```
for (i = first; i <= last; i++) {
  f(i);
}
```

in languages such as C or Java. As an illustration of its use, the program

```{.liquidsoap include="liq/for-loop.liq" from=header-b}
```

will print

```
This is number 0.
This is number 1.
This is number 2.
This is number 3.
This is number 4.
```

In practice, such loops could be used to add a bunch of numbered files
(e.g. `music1.mp3`, `music2.mp3`, `music3.mp3`, etc.) in a request queue for
instance. A `while` function is implemented similarly for your
convenience. However, keep in mind that some functions are simpler to express
directly as recursive functions than by using `for` or `while`, although it
might take some time for you to get accustomed to those.
-->

<!--
### Partial evaluation

The final thing to know about functions in Liquidsoap is that they support
_partial evaluation_\index{function!partial evaluation} of functions. This means that if you call a function, but
do not provide all the arguments, it will return a new function expecting only
the remaining arguments. For instance, consider the multiplication function

```{.liquidsoap include="liq/mul.liq"}
```

which is of type

```
(float, float) -> float
```

taking two floats and returning their products. We can then define a function
which will compute the double of its input by

```liquidsoap
double = mul(2.)
```

which is of type

```
(float) -> float
```

Since we have provided only the first argument to `mul`, the `double` will
define is still a function waiting for a second argument `x` and returning
`mul(2., x)`, as we can see in the interactive mode:

```
# def mul(x, y) = x * y end;;
mul : (float, float) -> float = <fun>
# double = mul(2.);;
double : (float) -> float = <fun>
# double(5.);;
- : float = 10.0
```

A typical use of this is when providing arguments which are functions. For
instance, if we want to print all the elements of a list without new lines
between them, we can do

```{.liquidsoap include="liq/list-print1.liq" from=header}
```

Here, the function `print`\indexop{print} is of type

```
(?newline : bool, 'a) -> unit
```

and we only provide one argument (the one labeled `newline`) out of two. Without
partial evaluation, we would have had to write

```{.liquidsoap include="liq/list-print2.liq"}
```

which is somewhat more heavy.

-->

<!-- this is a source of errors (e.g. `list.hd([1,2,3])`) which are however
 easily detected by typing -->

Records and modules {#sec:records}
-------------------

### Records

Suppose that we want to store and manipulate structured data. For instance, a
list of songs together with their duration and tempo. One way to store each song
is as a tuple of type `string * float * float`, but there is a risk of confusion
between the duration and the length which are both floats, and the situation
would of course be worse if there were more fields. In order to overcome this,
one can use a _record_\index{record} which is basically the same as a tuple, excepting that
fields are named. In our case, we can store a song as

```{.liquidsoap include="liq/record-song.liq" to=footer}
```

which is a record with three fields respectively named `filename`, `duration`
and `bpm`. The type of such a record is

```
{filename : string, duration : float, bpm : float}
```

which indicates the fields and their respective type. In order to access a field
of a record, we can use the syntax `record.field`. For instance, we can print
the duration with

```{.liquidsoap include="liq/record-song.liq" from=header-b}
```

### Modules

Records are heavily used in Liquidsoap in order to structure the functions of
the standard library. We tend to call _module_\index{module} a record with only functions, but
this is really the same as a record. For instance, all the functions related to
lists are in the `list` module and functions such as `list.hd` are fields of
this record. For this reason, the `def`{.liquidsoap}\indexop{def} construction allows adding
fields in record. For instance, the definition

```{.liquidsoap include="liq/list.last.liq"}
```

adds, in the module `list`, a new field named `last`, which is a function which
computes the last element of a list. Another shorter syntax to perform
definitions consists in using the `let`\indexop{let} keyword which allows assigning a value
to a field, so that the previous example can be rewritten as

```{.liquidsoap include="liq/list.last2.liq"}
```

If you often use the functions of a specific module, the `open`\indexop{open} keyword allows
using its fields without having to prefix them by the module name. For instance,
in the following example

```{.liquidsoap include="liq/list.last3.liq" from=header to=footer}
```

the `open list` directive allows directly using the functions in this module: we
can simply write `nth` and `length` instead of `list.nth` and `list.length`.

<!-- \TODO{def replaces....} -->

### Values with fields

A unique feature of the Liquidsoap language is that it allows adding fields to
any value. We also call them _methods_\indexop{method} by analogy with object-oriented
programming. For instance, we can write

```{.liquidsoap include="liq/meth-song.liq" to=footer-a}
```

which defines a string (`"test.mp3"`) with two methods (`duration` and
`bpm`). This value has type

```
string.{duration : float, bpm : float}
```

and behaves like a string, e.g. we can concatenate it with other strings:

```{.liquidsoap include="liq/meth-song.liq" from=header-b to=footer-b}
```

but we can also invoke its methods like a record or a module:

```{.liquidsoap include="liq/meth-song.liq" from=header-c to=footer-c}
```

The construction `def replaces`{.liquidsoap} allows changing the main value
while keeping the methods unchanged, so that

```{.liquidsoap include="liq/meth-song.liq" from=header-d}
```

will print

```
newfile.mp3
123.0
```

(note that the string is modified but not the fields `duration` and `bpm`).

#### Examples

The `http.get`\indexop{http.get} function, which retrieves a webpage over http, has the type:

```
(?headers : [string * string], ?http_version : string?, ?redirect : bool,
 ?timeout : float?, ?normalize_url : bool?, string) ->
string.{headers : [string * string],
        http_version : string,
        status_code : int,
        status_message : string}
```

It returns a string (the contents of the webpage) with fields specifying the
returned headers, the status message and the version used by the protocol. A
typical use is

```{.liquidsoap include="liq/http.get.liq" from=header}
```

Another typical example is the `rms`\index{RMS} operator, which takes a source as argument,
and returns the same source together with an added method named `rms` which
allows retrieving the current value for the RMS (which is a measure of sound
intensity). The RMS of a source can thus be logged every second in a file as
follows (functions concerning files and threads are explained in
[there](#sec:stdlib)):

```{.liquidsoap include="liq/metrics-file2.liq" from=header}
```

When the return type of a function has methods, the help of Liquidsoap displays
them in a dedicated section. For instance, every function returning a source,
also returns methods associated to this source, such as the `skip`\indexop{skip} function
which allows skipping the current track (those methods are detailed in [a
section below](#sec:source-methods)). If we ask for help about the `playlist`
operator by typing

```
$ liquidsoap -h playlist
```

we can observe this: the help displays, among other,

```
Methods:

 * reload : (?empty_queue : bool, ?uri : string?) -> unit
     Reload the playlist.

 * skip : () -> unit
     Skip to the next track.
```

This indicates that the returned source has a `reload` method, which allows
reloading the playlist, possibly specifying a new file, as well as the `skip`
method described above. If you try at home, you will see that they are actually
many more methods.

### Optional fields {#sec:optional-fields}

\index{record!optional field}

Sometimes a function needs to accept a record that may or may not have a
particular field. There are two ways to handle this.

The first uses the `x.foo ?? default` syntax, which evaluates to the field value
when it is present or to the default otherwise:

```{.liquidsoap include="liq/optional-field.liq" from=header to=footer}
```

The type of this function reflects the optional field with `?`:

```
f : (int, 'a.{add? : int}) -> int = fun (x, options) -> ...
```

The second approach uses the `x?.foo` safe-navigation operator, which returns
the field value or `null` when the field is absent. It can be chained and works
with method calls:

```{.liquidsoap include="liq/safe-navigation.liq" from=header}
```

### References

You should now be able to fully understand the type given to references. We
recall for instance that the type of `ref(5)` is

```
(() -> int).{exchange : (int) -> int, set : (int) -> unit}
```

This means that such a reference consists of a function of type `() -> int`,
taking no argument and returning an integer (the current value of the
reference), together with two methods. The method `set`, of type
`(int) -> unit`, takes as argument an integer and, when called, modifies the
value of the reference according to the argument. The method `exchange`, of type
`(int) -> int`, does the same and returns the previous value. Since a reference
`r` can be considered as a function, this explains why we have been writing
`r()` to get its value. In order to modify its value, say set it to 7, we can
call the method `set` and write `r.set(7)`{.liquidsoap}. In fact, the syntax
`r := 7`{.liquidsoap} is simply a shorthand for this.

Patterns {#sec:patterns}
--------

\index{pattern}

_Patterns_ are a concise way to extract values from structured data such as lists, tuples, and records, and assign them to variables. For instance, we have already seen the basic form

```{.liquidsoap include="liq/tuple-let.liq" from=header to=footer}
```

for tuples: given a triplet `t` of values, it states that we should call `n` (resp. `x`, resp. `s`) the first (resp. second, resp. third) element before executing the rest of the code. More generally, patterns can be combined arbitrarily.

### Tuple patterns

Tuple patterns destructure each element positionally. The special placeholder `_` ignores a value:

```{.liquidsoap include="liq/pattern-tuple.liq" from=header to=footer}
```

### List patterns

List patterns can be used in order to name the elements of a list, similarly as for tuples. For instance, we can name the three elements of a list with three elements as follows:

```{.liquidsoap include="liq/pattern-list.liq" from=header to=footer}
```

In the case where we do not know in advance the precise length of the list (which is the usual situation), we can use a *spread*, which is a pattern of the form `...var`, which will collect the list of the remaining elements. For instance, in

```liquidosap
let [x, y, ...l] = [1, 2, 3, 4]
# x = 1, y = 2, l = [3, 4]
```

we state that we want to call `x` and `y` the two first elements, and `l` the tail of the list. This can also be combined with other patterns such as place holders:

```{.liquidsoap include="liq/pattern-list-spread.liq" from=header to=footer}
```

In case, we do not care about the remaining elements, we can simply use the pattern `...` (without a variable name:

```{.liquidsoap include="liq/pattern-list-spread-any.liq" from=header to=footer}
```

Spreads also work "backwards", i.e. we can capture the last elements of a list as follows:

```{.liquidsoap include="liq/pattern-list-spread-back.liq" from=header to=footer}
```

### Record and module patterns

Record patterns extract named fields. A spread captures the remaining fields as
a record:

```{.liquidsoap include="liq/pattern-record.liq" from=header to=footer}
```

Module patterns additionally capture the base value alongside the fields:

```{.liquidsoap include="liq/pattern-module.liq" from=header to=footer}
```

Optional fields can be captured with `?`, yielding `null` when absent:

```{.liquidsoap include="liq/pattern-optional.liq" from=header to=footer}
```

### Patterns in function arguments

Patterns are also valid directly in function argument positions. For instance,

```{.liquidsoap include="liq/pattern-argument.liq" from=header to=footer}
```

### Patterns without `let`

The `let`{.liquidsoap} keyword is optional in front of a tuple pattern or a list
pattern, so that a definition which destructures a value reads like any other
definition. The same position also accepts a type annotation:

```{.liquidsoap include="liq/pattern-no-let.liq" from=header to=footer}
```

Record and module patterns are the exception, and they keep their
`let`{.liquidsoap}. The reason is that Liquidsoap reads an opening curly bracket
as the beginning of a function with no argument, so that

```{.liquidsoap include="liq/bad/pattern-record.liq" to=footer}
```

is rejected with

```
At bad/pattern-record.liq, line 1, char 6:
{title, artist} = {title = "Sing", artist = "Travis"}

Error 2: Parse error
```

Writing `let {title, artist} = ...`{.liquidsoap} fixes it.

Advanced values
---------------

In this section, we detail some more advanced values than the ones presented in
[previous sections](#sec:basic-values). You are not expected to be understanding
those in details for basic uses of Liquidsoap.

### Errors {#sec:errors}

In the case where a function does not have a sensible result to return, it can raise an
_error_\index{error}. Typically, if we try to take the head of the empty list without
specifying a default value (with the optional parameter `default`), an error will be raised.
By default, this error will stop the script, which is usually not a desirable
behavior. For instance, if you try to run a script containing

```{.liquidsoap include="liq/list.hd-empty.liq" from=header}
```

the program will exit printing

```
Error 14: Uncaught runtime error:
type: not_found,
message: "no default value for list.hd",
stack: at .../libs/list.liq, line 23 char 11 - line 26 char 9,
...
at list.hd-empty.liq, line 4, char 0-11
```

This means that the error named "`not_found`"\indexop{not\_found} was raised, with a message
explaining that the function did not have a reasonable default value of the head
to provide. The stack below lists the calls which led to the error, starting
inside the standard library and ending at the line of our script, here the call
to `list.hd`.

In order to avoid this, one can _catch_ exceptions with the syntax

```
try
  code
catch err do
  handler
end
```

This will execute the instructions `code`: if an error is raised at some point
during this, the code `handler` is executed, with `err` being the error. For
instance, instead of writing

```{.liquidsoap include="liq/list.hd-default.liq" to=footer}
```

we could equivalently write

```{.liquidsoap include="liq/list.hd-catch.liq" to=footer}
```

which states that we should return `0` if the call to `list.hd` raises an error.

The name and message associated to an error are carried by the error itself, as
the methods `kind` and `message`, so that we write `err.kind`{.liquidsoap} and
`err.message`{.liquidsoap}. The functions `error.kind`\indexop{error.kind} and
`error.message`\indexop{error.message} give the same two values.

Typically, when reading from or writing to a file, errors will be raised when a
problem occurs (such as reading from a non-existent file or writing a file in a
non-existent directory) and one should always check for those and log the
corresponding message:

```{.liquidsoap include="liq/file.write-bad.liq" from=header}
```

We can also restrict the catch to some errors, by writing a colon and the list
of the errors we want to handle. The other errors keep propagating. A
`finally`\indexop{finally} block can be added at the end, and Liquidsoap runs it
in both cases, whether an error was raised or not, which is where we close a
file or release a resource:

```{.liquidsoap include="liq/list.hd-catch-kind.liq" from=header}
```

This prints the two messages and gives `0` to `x`.

The `catch` part is optional. A `try` with only a `finally` runs its cleanup
and lets the error propagate to the caller, which can then handle it where it
makes more sense:

```{.liquidsoap include="liq/try-finally.liq" from=header}
```

prints that the configuration is opened, then closed, and finally that it could
not be read.

Errors can be raised from Liquidsoap with the function `error.raise`, which
takes as arguments the error to raise and the error message. For instance:

```{.liquidsoap include="liq/error.raise.liq" from=header}
```

Finally, we should mention that all the errors should be declared in advance
with the function `error.register`, which takes as argument the name of the new
error to register:

```{.liquidsoap include="liq/error.register.liq" from=header}
```

#### Errors raised by Liquidsoap

The errors above are raised by scripts, including the standard library. Most
errors raised by Liquidsoap itself can be caught in the same way. This matters
as soon as a value only known while the script runs ends up as the parameter of
an operator: a setting read from the environment, a value sent over the telnet
server, the answer of a web service. If the value is wrong, we would rather log
it and carry on than see the whole radio stop. For instance, `filter.rc` only
accepts `"low"` and `"high"` as `mode`, and here we take it from an environment
variable:

```{.liquidsoap include="liq/error-catch-invalid.liq" from=header to=footer}
```

If `FILTER_MODE` holds something else, the error is caught and we play the
music without the filter, after logging

```
[lang:3] Invalid filter: Invalid value: valid values are low|high
```

Without the `try`, Liquidsoap would refuse to start, as it always does for an
invalid parameter. The most common kinds of errors raised by Liquidsoap are

- `error.invalid`: an invalid value for a parameter,
- `error.clock`: a clock conflict, such as two sources which are already
  running in different clocks being combined, see
  [there](#sec:clock-errors),
- `error.not_found`, `error.failure`, `error.system` (for errors coming from the
  operating system) and `error.eval` for the general errors of Liquidsoap's
  internals.

Some functions also raise errors of their own kind, such as `error.file` when a
file cannot be read, `error.http` or `error.json`.

Restricting the `catch` to the kinds we expect, as above, is a good habit: an
error of another kind is not ours to handle, and it keeps propagating as if the
`try` was not there. Errors which do not mean that the script did something
wrong, such as the internal signal used to stop Liquidsoap or a bug in
Liquidsoap itself, cannot be caught.

#### Reading uncaught errors

An error which nobody catches in the main script stops Liquidsoap before it
starts streaming, with an error message such as the one for `list.hd` above. An
error raised later, in a function run by `thread.run` or in a callback, cannot
stop the script, which is already streaming: Liquidsoap logs it and only that
function is aborted. An error in the handler of a telnet command is not logged:
it is sent back to the client, on a line beginning with `ERROR:`. Consider the
following script, where a telnet command `filter` sets the mode of a new filter
in a function run by `thread.run`:

```{.liquidsoap include="liq/error-thread-uncaught.liq" from=header}
```

Running `filter foo` on the telnet server logs

```
[runtime:1] Uncaught error.invalid: Invalid value: valid values are low|high
[runtime:1]   at error-thread-uncaught.liq, line 6, char 30-36
[runtime:1]   at .../libs/thread.liq, line 21, char 11-14
[runtime:1]   at error-thread-uncaught.liq, line 6, char 15-61
```

The first line gives the kind of the error and its message. The following lines
give the positions in the script which led to the error. The first one is the
value which was refused, here `mode()` on line 6 of the file, and the next ones
are the calls through which it was passed, here the one to `thread.run` in the
standard library and the one to `filter.rc`.

When the error comes from Liquidsoap's internals, as here, the log also says,
at level 4, which internal error it comes from and where in the code of
Liquidsoap it was raised:

```
[runtime:4] Raised from OCaml exception: Liquidsoap_lang_values__Error.Invalid_value(_, "valid values are low|high", _)
[runtime:4] Raised at Filter_rc.(fun) in file "src/core/operators/filter_rc.ml", lines 119-120, characters 14-77
[runtime:4] Called from ...
```

Those lines are mostly useful to the developers of Liquidsoap, and they are the
ones to include when reporting a bug, by setting `settings.log.level := 4` if
needed. In a script, the internal error is also given by the `origin` method of
the error, which is `null` for the errors raised by scripts.

Instead of letting the error reach the log, we can pass a handler to
`thread.run` with its `on_error` argument. It receives the error, whose kind
says what went wrong:

```{.liquidsoap include="liq/error-on_error.liq" from=header}
```

Finally, the function `error.on_error`\indexop{error.on\_error} registers a
function which is called on every error raised while the script runs, with the
error and its methods `kind`, `message`, `trace` and `origin`, whether it is
caught or not. This is useful to report errors to a monitoring system, but
beware that the standard library raises and catches some errors for its own
purposes, so the function should only act on the kinds it is interested in.

### Nullable values

It is sometimes useful to have a default value for a type. In Liquidsoap, there
is a special value for this, which is called `null`\indexop{null}. Given a type `t`, we write
`t?` for the type of values which can be either of type `t` or be `null`: such a
value is said to be _nullable_. For instance, we could redefine the `list.hd`
function in order to return null (instead of raising an error) when the list is
empty:

```{.liquidsoap include="liq/list.hd-null.liq" to=footer-a}
```

whose type would be

```
(['a]) -> 'a?
```

since it takes as argument a list whose elements are of type `'a` and returns a
value which is either of type `'a` or `null`.

In order to use a nullable value, one typically uses the construction `x ?? d`
which is the value `x` excepting when it is null, in which case it is the
default value `d`. For instance, with the above head function:

```{.liquidsoap include="liq/list.hd-null.liq" from=header-b}
```

Some other useful functions include

- `null.defined`: test whether a value is null or not,
- `null.get`: obtain the value of a nullable value supposed to be distinct from `null`,
- `null.case`: execute a function or another, depending on whether a value is
  null or not.

<!--
### Iterators

TODO: not including this for now, this is too experimental I feel

An _iterator_ on a type `t` is an element of the type `() -> t?`, i.e., a getter
of nullable `t`: it consists of a function taking no argument which, each time
it is called returns either an element of type `t` or `null`. We can think of
this as encoding a possibly finite enumeration of elements of type `t`: the
function will successively return all the elements, and then `null` when there
are no more elements. Given an iterator `iter`, we can use `for` notation in
order to .............................;

```{.liquidsoap}
for i = iter do
  e
end
```

For instance, the function `file.lines.iterator` constructs an iterator over the
lines of the file

TODO......

see #1252

```{.liquidsoap include="liq/file.iterator.liq" from=header}
```
-->

<!--
```{.liquidsoap include="liq/for-iterator.liq"}
```
-->

Configuration and preprocessor
------------------------------

Liquidsoap has a number of features (such as its preprocessor) which allow
useful operations on the scripts, but cannot really be considered as part of the
core language itself. Those are presented below.

### Configuration {#sec:configuration}

The main configuration\index{configuration} options are accessed through
functions whose name are prefixed by `settings`. These settings affect the
overall behavior of Liquidsoap. Each setting is a reference: this means that,
given a setting, we can obtain its value by applying it to `()` and we can
change its value by using the `:=` syntax. For instance, the samplerate used for
audio in Liquidsoap is controlled by the `settings.frame.audio.samplerate`
setting. We can thus display its current value with

```{.liquidsoap include="liq/samplerate-get-print.liq" from=header}
```

and change its value to 48kHz (the default being 44.1kHz) by adding the
following command at the beginning of our script:

```{.liquidsoap include="liq/set.liq" from=header}
```

Or we can increase the verbosity of the log messages with

```{.liquidsoap include="liq/set2.liq" from=header}
```

which sets the maximum level of shown log messages to 4, the default being 3. We
recall that the log levels are 1 for critical messages, 2 for severe issues, 3
for important messages, 4 for information and 5 for debug messages.

You can obtain the list of all available settings, as well as their default
value with the command

```
liquidsoap --list-settings
```

For instance, the documentation about the `frame.duration` setting is

```
### Frame duration in seconds

Set frame duration, in seconds. This setting controls the latency of the
streaming system. When set to a smaller value, latency is reduced at the
expense of more data consumption. When set to a larger value, CPU and memory
usage should go down but latency should increase. Tweaking frame duration is
tricky but needed when dealing with latency or getting soundcard I/O
correctly synchronized with liquidsoap.

settings.frame.duration := 0.02
```

The value `0.02` at the bottom indicates the default value.

### Including other files

It is often useful to split your script over multiple files, either because it
has become quite large, or because you want to be able to reuse common functions
between different scripts. You can include a file `file.liq` in a script by
writing

```{.liquidsoap include="liq/include.liq" from=header}
```

which will be evaluated as if you had pasted the contents of the file in place
of the command.

For instance, this is useful in order to store passwords out of the main file, in
order to avoid risking leaking those when handing the script to some other
people. Typically, one would have a file `passwords.liq` defining the passwords
in variables, e.g.

```{.liquidsoap include="liq/passwords.liq" from=header to=footer}
```

and would then use it by including it:

```
%include "passwords.liq"

radio = ...
output.icecast(%mp3, host="localhost", port=8000,
               password=radio_pass, mount="my-radio.mp3", radio)
```

so that passwords are not shown in the main script.

### Conditional execution

Liquidsoap embeds a preprocessor which allows including or not part of the code
depending on some conditions. For instance, the following script will print
something depending on whether the function `input.alsa` is defined or not:

```{.liquidsoap include="liq/ifdef.liq" from=header}
```

This is useful in order to have some code being executed depending on the
compilation options of Liquidsoap (the above code will be run only when
Liquidsoap has the support for the ALSA library) and is used intensively in the
standard library. The command `%ifndef` can similarly be used to execute code
when a function is not defined. We can also execute a portion of code whenever
an encoder is present using `%ifencoder` (or `%ifnencoder` when an encoder is
not present), the end of the code in question being delimited with `%endif` as
above. For instance, suppose that we want to encode a file in mp3, if Liquidsoap
was compiled with support for it, and otherwise default to wave. This can be
achieved with

```{.liquidsoap include="liq/ifencoder.liq" from=header}
```

Finally, the command `%ifversion` can be used to execute some code
conditionally, depending on the version of Liquidsoap:

```{.liquidsoap include="liq/ifversion.liq" from=header}
```

This is quite useful in order to provide a script which is compatible with
multiple versions of Liquidsoap (note that this functionality was only
introduced in version 2.0, and thus unfortunately cannot be used in order to
ensure backward compatibility with versions earlier than this).

Standard functions {#sec:stdlib}
------------------

In this section, we detail some of the most useful general purpose functions
present in the standard library. The functions related to sound and streaming
are mentioned in [next section](#sec:quick-streams) and detailed in subsequent
chapters.

### Type conversion

The string representation of any value can be obtained with the
`string`\indexop{string} function:

```{.liquidsoap include="liq/string-of-value.liq" from=header}
```

Most expected type conversion function are implemented with names of the form
`A_of_B`. For instance, we can convert a string to an integer with
`int_of_string`:

```{.liquidsoap include="liq/int_of_string.liq" from=header}
```

### Files

The\index{file} whole contents of a file can be obtained with the function `file.contents`:

```{.liquidsoap include="liq/file.contents.liq"}
```

In the case where the file is big, it is advisable to use `file.read`, whose type is

```
(string) -> () -> string
```

and returns a function which successively reads chunks of the file until the
end, in which case the empty string is returned. The contents of a file can be
dumped using it by

```{.liquidsoap include="liq/file.read.liq"}
```

Other useful functions are

- `file.exists`: test whether a file exists,
- `file.write`: write in a file,
- `file.remove`: remove a file,
- `file.ls`: list the files present in a directory.

Also, convenient functions for working on paths\index{path} are present in the `file` and `path`
module:

- `file.extension`: get the extension of a file,
- `file.temp`: generate a fresh temporary filename,
- `path.dirname`: get the directory of a path,
- `path.basename`: get the file name without the directory from a path,
- `path.home.unrelate`: expand a leading `~` into the home directory of the user,

and so on.

### Structured data

Sooner or later our script has to read data written by somebody else: the
settings of a playout system, the list of the shows of the week, the answer of a
web service. The usual formats for such data are JSON, YAML\index{YAML} and
XML\index{XML}, and Liquidsoap reads the three of them. JSON is detailed in
[there](#sec:json), YAML and XML follow the same pattern. All three
are always available, whichever optional libraries Liquidsoap was compiled with.

Suppose that we have a YAML configuration file `config.yaml` which contains

```
name: My Radio
volume: 0.8
```

The parsing is driven by the type we ask for. We write `let
yaml.parse`\indexop{yaml.parse} (resp. `let xml.parse`\indexop{xml.parse}),
then a variable annotated with the shape we expect, and Liquidsoap fills it in
from the contents of the file:

```{.liquidsoap include="liq/yaml.parse.liq" from=header}
```

An integer in the data is parsed as an `int` and widens to a `float` when we ask
for a float, so that `volume: 1` would be accepted above. Liquidsoap embeds its
own YAML parser, which covers the subset of YAML that people write by hand: a
file using the less common parts of the specification is refused. The other
direction is `yaml.stringify`\indexop{yaml.stringify}, which turns any value
into YAML.

Often the data we read is data we wrote ourselves: a script which saves its
state to a file, in order to find it again after a restart, has to read it back
with the type of that state. Writing this type by hand is tedious, and we would
have to remember to change it each time the state changes. Instead, the
annotation `%typeof(...)`\indexop{\%typeof} stands for the type of an
expression. Here, we keep the history of the tracks we played in a JSON file:

```{.liquidsoap include="liq/typeof.liq" from=header to=footer}
```

The type of `history()` is only known once `save_track` adds records to it,
which happens after the annotation in the script. This is not a problem:
Liquidsoap uses the type as it ends up once the whole script has been checked,
here `[{artist : string, title : string}]`. The expression inside `%typeof(...)`
is never evaluated, so that `history()` is not called when the file is read. It
can be any expression, so that `%typeof(x.foo)` and `%typeof(x).foo` both stand
for the type of the field `foo` of `x`.

When the data we keep grows beyond a file we rewrite entirely, Liquidsoap can
talk to an SQLite database\index{SQLite} with the `sqlite`\indexop{sqlite}
function, which takes the path of the database file and returns methods to
create tables, insert rows and query them:

```{.liquidsoap include="liq/sqlite-playlog.liq" from=header}
```

### HTTP

\index{HTTP}

Distant files can be retrieved over http using `http.get`. For instance, the
following script will fetch and display the list of changes in Liquidsoap:

```{.liquidsoap include="liq/https.get.liq" from=header}
```

Other useful functions are

- `http.post`: to send data, typically on forms,
- `http.put`: to upload data,
- `http.delete`: to delete resources.

Liquidsoap also features an internal web server called _harbor_, which allows serving
web pages directly from Liquidsoap, which can be handy to present some
data related to your script or implement some form of advanced interaction. This
is described on details in [there](#sec:harbor).

### System

\index{argument!commandline}

The arguments passed on the command line to the current script can be retrieved
using the `argv`\indexop{argv} function. Its use is illustrated in
[there](#sec:offline-processing).

The current script can be stopped using the `shutdown`\indexop{shutdown} function which cleanly
stops all the sources, and so on. In case of emergency, the application can be
immediately stopped with the `exit`\indexop{exit} function, which allows specifying an exit
code (the convention is that a non-zero code means that an error occurred). The
current script can also be restarted using `restart`\indexop{restart}.

The path of the script being run is given by
`liquidsoap.script.path`\indexop{liquidsoap.script.path}, of type `string?`. The
value is `null` when there is no script file, for instance in an interactive
session. Combined with `path.dirname`, it lets a script find the files sitting
next to it, wherever we copy the whole directory:

```{.liquidsoap include="liq/script-path.liq" from=header to=footer}
```

In order to execute other programs\index{process} from Liquidsoap, you can use the function
`process.read` which executes a command and returns the text it wrote in the
standard output. For instance, in the script

```{.liquidsoap include="liq/process.read.liq" from=header}
```

we use the `find` command to find files in the `~/Music` directory and pipe it
through `wc -l` which will count the number of printed lines, and thus the
number of files. In passing, in practice you would do this in pure Liquidsoap
with

```{.liquidsoap include="liq/process.read2.liq" from=header to=footer}
```

There is also the quite useful variant called `process.read.lines`, which
returns the list of lines written on the standard output. Typically, suppose
that we have a script `generate-playlist` which outputs a list of files to play,
one per line. We can play it by feeding it to `playlist.list` which plays a list
of files:

```{.liquidsoap include="liq/process.read.lines.liq" from=header}
```

The more elaborate variant `process.run` allows retrieving the return code of
the program, set a maximal time for the execution of the program and _sandbox_
its execution, i.e. restrict the directories it has access to in order to
improve security (remember that executing programs is dangerous, especially if
some user-contributed data is used). This is further detailed in
[there](#sec:run-external).

### Threads

\index{thread}

The function `thread.run`\indexop{thread.run} can be used to run a function asynchronously in a _thread_, meaning
that the function will be executed in parallel to the main program and will not
block other computations if it takes time. It takes four optional arguments:

- `delay`: if specified, the function will not be run immediately, but after the
specified number of seconds,
- `every`: if specified, the function will be run regularly, every given number
of seconds,
- `on_error`: a handler called with the error when the function raises one. When
we pass `on_error`, the errors raised by the function are silenced unless the
handler raises them again,
- `domain`: the worker of the scheduler we want the function to run on, as
reported by `runtime.domain()`\indexop{runtime.domain}. Every rerun stays on
that worker.

#### Phone ring

For instance, we can simulate the sound of a hanged phone by playing a sine and
switching the volume on and off every second. This is easily achieved as
follows:

```{.liquidsoap include="liq/hanged-phone.liq" from=header}
```

Here, we amplify the sine by the contents of a reference `volume` (or, more
precisely, by a getter which returns the value of the reference). Its value is
switched between `0.` and `1.` every second by the function `change`. The switch
is wrapped in a call to `atomic`, which we explain [below](#sec:shared-state).

#### Auto-gain control

A perhaps more useful variant of this is _auto-gain control_\index{automatic gain control}. We want to adjust
the volume so that the output volume is always roughly -14 LUFS, which is a
standard sound loudness measure. One way to do this is to regularly check its
value and increase or lower the volume depending on whether we are below or above
the threshold:

```{.liquidsoap include="liq/agc.liq" from=header}
```

Here, we have a source `pre` which we amplify by the value of the reference
`volume` in order to define a source `post`. On both sources, the `lufs`
function instructs that we should measure the LUFS\index{LUFS}, which value can be obtained
by calling the `lufs` and `lufs_momentary` methods attached to the
sources. Regularly (10 times per second), we run the function `adjust`, which
computes in `gain` the coefficient needed to reach -14 LUFS and multiplies the
volume by it (to be precise, we actually divide the distance to -14 by 20 in
order not to change the volume too abruptly, and we constrain the volume in the
interval [0.01,10] in order to keep sane values). Here again, the update of
`volume` is wrapped in a call to `atomic`, see [below](#sec:shared-state).

Of course, in practice, you do not need to implement this by hand: the operator
`normalize`\indexop{normalize} does this for you, and more efficiently than in the above
example. But it is nice to see that you could if you needed, to experiment with
new strategies for managing the gain for instance.

#### Conditional execution

Another useful function is `thread.when`\indexop{thread.when}, which executes a
function when a predicate (a boolean getter, of type `{bool}`) becomes true. By
default, the value of the predicate is checked every half second, this can be
changed with the `every` parameter. For instance, suppose that we have a file
named "`song`" containing the path to a song, and we want that each time we
change the contents of this file, the new song is played. This can be achieved
as follows:

```{.liquidsoap include="liq/thread.when.liq" from=header}
```

We begin by creating `q` which is a request queue, i.e. some source on which we
can push new songs (those are detailed in [there](#sec:request.queue)) and
`song` which is a getter which returns the contents of the file. We then use
`thread.when` on the predicate `getter.changes(song)` (which is true when the
contents of `song` changes) in order to detect changes in `song` and, when this
is the case, actually push the song on the request queue.

As a variation on previous example, we can program a clock which will read the
time at the beginning of every hour as follows:

```{.liquidsoap include="liq/thread.when2.liq" from=header}
```

Namely, the condition `0m` is true when the minute of the current time is zero,
i.e. we are the beginning of the hour: when this is the case we push in the
queue a request to say the current time. Note that even though the condition is
checked very regularly, the function `read_time` is called only once at the
beginning of every hour: this is because, by default, `thread.when` waits for
the condition to become false before executing the function again (this can be
altered with the `changed` parameter of `thread.when`).

#### Working on demand

Suppose that we want to send the metadata of each track to a website. The
website may take several seconds to answer, so the request should not be made
in the streaming thread. We could register our handler with
`synchronous=false`, but two handlers can then run at the same time when tracks
follow each other quickly, and the website might receive the older track last.
The function `thread.task`\indexop{thread.task} avoids this problem. It takes a
function, and returns a task whose `wake_up` method runs the function in
another thread:

```{.liquidsoap include="liq/thread.task.liq" from=header to=footer}
```

The handler `handle_metadata` stores the metadata in the reference `playing` and
wakes up the task. Both operations are immediate, so we can register the handler
with `synchronous=true`. The function `publish` then sends the contents of
`playing`.

A task never runs its function twice at the same time. When `wake_up` is called
while the function is running, the function runs once more after it returns,
even if `wake_up` was called several times. The website might thus miss a track
which was quickly replaced, but the last run of the function always sends the
current one.

A task exists until its `stop` method is called: it should be created once, at
the beginning of the script, and not in a handler.

#### Sharing state between threads {#sec:shared-state}

The phone ring and auto-gain control examples above share a reference between
the thread we started and the rest of the script. Liquidsoap runs script code
on several cores at once, so the thread which runs `change` and the thread
which reads `volume` to amplify the sine can be busy at the very same moment.
Updating a reference from its own value, as we do in the phone example, is two
operations: we read `volume`, then we write the new value. Another thread can
read the same old value in between, and the two updates then produce one single
change instead of two.

The `atomic`\indexop{atomic} function groups operations which must not be seen
half-done. It takes a function with no argument, runs it and returns its value,
and no other atomic section runs during that time:

```{.liquidsoap include="liq/atomic.liq" from=header to=footer}
```

Two rules apply inside an atomic section: never wait for another thread, and
never call a method of a source. Waiting or calling a source method holds up
every other atomic section for as long as the call lasts.

By default, all the atomic sections of a script wait for each other, even when
they have nothing in common. A section which takes time, for instance because it
uses files, should have its own lock, which is created with
`atomic.lock`\indexop{atomic.lock} and passed as the `lock` argument of
`atomic`.
For instance, we can count the tracks we have played in a file named "`count`":

```{.liquidsoap include="liq/atomic.lock.liq" from=header to=footer}
```

The function `update` reads the file and writes it again with the next number.
If two of them ran at the same time, both could read the same number and we
would miss a track. Here, a section only waits for the other sections using
`count_lock`, and the rest of the script is not slowed down. All the sections
which use the file should be given this same lock.

When the group is exactly "read the value, then write a new one", the method
`exchange`\indexop{exchange} of references does it in one operation, and we do
not need a section at all. For instance, `n.exchange(0)`{.liquidsoap} empties a
counter and gives us the count it held, with no chance of losing what another
thread added in the meantime.

Finally, several values which have to agree with each other are best kept in a
record, itself held in a single reference. Writing the reference replaces all
the fields at once, so no section is needed:

```{.liquidsoap include="liq/shared-record.liq" from=header}
```

### Time

In case you need it, the current time\index{time} can be retrieved using the
`time` function. This function returns the number of seconds since the 1st of
January 1970, which is mostly useful to measure duration by considering the
difference between two points in time. For instance, we can compute the time
taken by the execution of a function `f` with

```{.liquidsoap include="liq/time-duration.liq" from=header}
```

which stores the time before and after the execution of `f` and displays the
difference. As a useful variant, the function `time.up`\indexop{time.up} returns the
_uptime_\index{uptime} of the script, i.e. the number of seconds since the
beginning of its execution.

In order to retrieve time in more usual notations, you can use the functions
`time.local` and `time.utc` which return a record containing the usual
information (year, month, day, hour, etc.), respectively according to the
current time zone and the Greenwich mean time. For instance, we can print the
current date with

```{.liquidsoap include="liq/time.liq" from=header}
```

If you do not need to manipulate time components and only print time, this can
also be more conveniently done with the `time.string`\indexop{time.string} function which takes a
string as argument and replaces `%Y` by the year, `%m` by the month and so on,
so that we can do

```{.liquidsoap include="liq/time2.liq" from=header}
```

Finally, we mention here that the time zone can be retrieved and changed with
the `time.zone`\indexop{time.zone} function:

```{.liquidsoap include="liq/time.zone.liq" from=header}
```

Streams in Liquidsoap {#sec:quick-streams}
---------------------

Apart from the general-purpose constructions of the language described above,
Liquidsoap also has constructions dedicated to building streams: after all this
is what we are all here for. Those are put to practice in [the next
chapter](#chap:workflow) and described in details in [the chapter
after](#chap:streaming). We however quickly recap here the main concepts and
operators.

### Sources

An operator producing a stream is called a _source_\index{source} and has a type of the form

```
source(audio=..., video=..., midi=...)
```

where the "`...`" indicate the _contents_\index{contents} that the source can generate, i.e. the
number of channels, and their nature, for audio, video and midi data, that the
source can generate. For instance, the `playlist` operator has (simplified) type

```
(?id : string, string) -> source(audio='a, video='b, midi='c)
```

we see that it takes as parameters an optional string labeled `id` (most
operators take such an argument which indicates its name, and is used in the
logs or the telnet) as well as a string (the playlist to play) and returns a
source (which plays the playlist...).

Some sources are _fallible_\index{fallibility}\index{source!fallible}, which means that they are not always available. For
instance, the sound input from a DJ over the internet is only available when the
DJ connects. We recall from [there](#sec:fallible) that a source can be made
infallible with the `mksafe` operator or by using a fallback to an infallible
source.

When we write a type ourselves and the contents do not matter, we can write
`source(_)`\indexop{source(\_)}. Any source is accepted where `source(_)` is
expected, and each place is checked on its own, so that sources with different
contents can sit in the same list:

```{.liquidsoap include="liq/source-any.liq" from=header}
```

### Encoders

Some outputs need to send data encoded in some particular format. For instance,
the operator which records a stream into a file, `output.file`, needs to know in
which format we want to store the file in, such MP3, AAC, etc. This is
specified by passing special parameters called _encoders_\index{encoder}. For instance, the
(simplified) type of `output.file` is

```
(?id : string?, format('a), {string}, source('a)) -> unit
```

We see that it takes the `id` parameter (a string identifying the operator), an
encoder (the type of encoders is `format(...)`), a string getter (the file where
we should save data, a getter so that we can change the name over time, for
instance to start a new file every hour) and a source. This means that we can
play our playlist and record it into an mp3 file as follows:

```{.liquidsoap include="liq/output.file-full.liq" from=header}
```

Here, `%mp3` is an encoder specifying that we want to encode into the mp3
formats. Encoders for most usual formats are available (`%wav` for wav,
`%fdkaac` for aac, `%opus` for opus, etc.) and are detailed [later
on](#sec:encoders).

### Requests

Internally, Liquidsoap does not directly deal with a file, but rather with an
abstraction of it called a _request_\index{request}. The reason is that some files require some
processing before being accessible. For instance, we cannot directly access a
distant mp3 file: we first need to download it and make sure that it has the
right format.

This is the reason why most low-level operators do not take files as arguments,
but requests. The main thing you need to know in practice is that you can create
a request from a file location, using the `request.create` function. For
instance, in the following example, we create a request queue `q`, on which we
can add requests to play in it using `q.push`. We define a function `play`,
which adds the file on the queue, by first creating a request from it. We then
use `list.iter` to apply this function `play` on all the mp3 files of the
current directory. The following script will thus play all the mp3 files in the
current directory:\indexop{request.queue}

```{.liquidsoap include="liq/request.queue-ls.liq" from=header}
```

### Main functions

The main functions in order to create and manipulate audio streams are

- `playlist`: plays a playlist,
- `fallback`: plays the first available source in a list,
- `switch`: plays a source depending on a condition,
- `crossfade`: fade successive tracks,
- `output.icecast`, `output.file.hls`, `output.file`: output on Icecast, an HLS
  playlist, or in a file,
- `request.queue`: create a queue that can be dynamically be fed with user's
  requests and will play them in the order they were received.

Their use is detailed in next chapter.

Script caching {#sec:caching}
--------------

\index{caching}

When Liquidsoap starts, it parses and type-checks your script along with the
entire standard library before running it. As the standard library has grown
(currently around 2000 functions), this phase can take several seconds on a
cold start and consume significant memory.

To avoid repeating this work on every run, since version 2.3.0, Liquidsoap
caches the result of type-checking. On the second and subsequent executions of
the same script, the cache is used instead of re-running the type-checker,
which can be *100× faster*. The difference is visible in startup logs:

Without caching:
```
[startup:3] stdlib hash computation: 0.03s
[startup:3] Typechecking stdlib: 3.37s
[startup:3] Typechecking main script: 0.00s
```

With caching:
```
[startup:3] Loading stdlib from cache!
[startup:3] stdlib cache retrieval: 0.10s
```

In addition to speed, loading from cache also significantly reduces memory
usage, typically from around 375 MB down to 80 MB.

#### Caching ahead of time

Scripts can be cached ahead of time without executing them using the
`--cache-only` flag, which is useful when building Docker images or packaging
deployments. Caching can be disabled with `--no-cache` or by setting the
environment variable `LIQ_CACHE` to anything other than `1` or `true`.

#### Cache locations

There are two cache locations:

- _System cache_: shared across all scripts and users, used for the standard
  library. On Unix, typically `/var/cache/liquidsoap`.
- _User cache_: specific to the user running the script. On Unix, typically
  `$HOME/.cache/liquidsoap`.

The current cache directory can be retrieved at runtime with
`liquidsoap.cache(mode="user")` or `liquidsoap.cache(mode="system")`.

#### Cache maintenance and security

A maintenance routine deletes cache files older than 10 days and caps the
cache at 20 files. It can be triggered manually with
`liquidsoap.cache.maintenance(mode=<mode>)`.

Cache files are *not encrypted*. User cache files may contain secrets such as
passwords embedded in your scripts. It is therefore important to:

- pass secrets via environment variables rather than hardcoding them,
- ensure that cache files have restricted permissions (the default is `0o600`
  for user cache files).

#### Cache environment variables

The cache behavior can be tuned with the following environment variables:

- `LIQ_CACHE`: disable caching when set to anything other than `1` or `true`,
- `LIQ_CACHE_SYSTEM_DIR` / `LIQ_CACHE_USER_DIR`: override the cache directories,
- `LIQ_CACHE_MAX_DAYS`: maximum age of a cache file before it is eligible for
  deletion (default: 10 days),
- `LIQ_CACHE_MAX_FILES`: maximum number of cache files to keep (default: 20).

#### Monitoring memory usage

As indicated above, caching should reduce the memory consumption of Liquidsoap.
If you are low on memory, and script caching is not available for some reason,
you can still instruct Liquidsoap
to run the OCaml memory compaction algorithm before starting, which recovers
most of the type-checking memory:

```{.liquidsoap include="liq/compact-before-start.liq" from=header}
```

If you want to monitor precisely memory consumption, Liquidsoap ships with
`runtime.memory`\indexop{runtime.memory} to inspect it from within a script:

```{.liquidsoap include="liq/runtime.memory-full.liq" from=header}
```

On my laptop this prints

```
{
  process_managed_memory="377.39 MB",
  total_virtual_memory="24.99 GB",
  total_physical_memory="16.40 GB",
  total_used_virtual_memory="15.98 GB",
  total_used_physical_memory="14.41 GB",
  process_virtual_memory="982.30 MB",
  process_physical_memory="587.79 MB",
  process_private_memory="527.38 MB",
  process_swapped_memory="0 B"
}
```

The four fields whose name begins with `total_` describe the machine, and the
five others describe the Liquidsoap process. The useful figure is
`process_private_memory`: memory exclusive to this Liquidsoap process. The
`process_physical_memory` figure (reported by `top` as RSS) includes shared
memory from dynamic libraries and will look much higher than the memory your
process actually owns.

If memory consumption is a concern, compile Liquidsoap without optional
components you do not use. The FFmpeg bindings in particular add a significant
chunk of shared memory due to the many libraries they pull in. Any optional
component not needed in your script can be safely omitted from the build to
reduce the footprint.
