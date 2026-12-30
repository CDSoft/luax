# Yet a PreProcessor

![](ypp-banner.svg)

[ypp]: README.md "Yet another PreProcessor"
[UPP]: https://codeberg.org/cdsoft/upp "Universal PreProcessor"
[Panda]: https://codeberg.org/cdsoft/panda "Pandoc add-ons (Lua filters for Pandoc)"
[Pandoc]: https://pandoc.org "A universal document converter"
[Typst]: https://typst.app/ "Compose papers faster"
[Lua]: http://www.lua.org/
[Codeberg]: https://codeberg.org/cdsoft/
[Graphviz]: http://graphviz.org/
[PlantUML]: http://plantuml.sourceforge.net/
[ditaa]: http://ditaa.sourceforge.net/
[blockdiag]: http://blockdiag.com/
[Asymptote]: http://asymptote.sourceforge.net/
[mermaid]: https://mermaidjs.github.io/
[gnuplot]: http://www.gnuplot.info/
[Figure]: https://codeberg.org/cdsoft/figure
[LuaX]: ../../README.md "Lua eXtended interpreter"
[Octave]: https://octave.org/

`ypp` is yet another preprocessor. It's an attempt to merge [UPP] and [Panda].
It acts as a generic text preprocessor as [UPP] and comes with macros
reimplementing most of the [Panda] functionalities (i.e. [Panda] facilities not
restricted to [Pandoc] but also available to softwares like [Typst]).

Ypp is a minimalist and generic text preprocessor using Lua macros.

It provides several interesting features:

- full [Lua]/[LuaX] interpreter
- variable expansion (minimalistic templating)
- conditional blocks
- file inclusion (e.g. for source code examples)
- script execution (e.g. to include the result of a command)
- diagrams ([Graphviz], [PlantUML], [ditaa], [Asymptote], [gnuplot], [blockdiag], [mermaid], [Octave], [Figure], ...)
- documentation extraction (e.g. from comments in source files)

## A note on freedom

The freedom to run, study, modify, and share software - the very freedoms
this license grants you - is inseparable from freedom of thought, freedom
of expression, and the pluralism of democratic societies.
Fascism, in all its forms, is the negation of these freedoms: it demands
conformity of thought, silences dissent, and persecutes those who differ.

By its very design, this software is therefore incompatible with fascist,
Nazi, and supremacist ideologies.
Not because its license forbids them - it does not and cannot, as that
would make it non-free - but because these ideologies are fundamentally
at odds with the values this project is built on.

If you use this software to promote fascism, you are not a member of
this community, whatever the license allows.
We invite you to reflect on the contradiction of building anything on
a foundation of freedom you would deny to others.

## Contributing

See [`CONTRIBUTING.md`](../../CONTRIBUTING.md) for development and contribution guidelines.

## Releases

It is strongly recommended to build Ypp from source,
as this is the only reliable way to install the exact version you need.

However, if you do require precompiled binaries,
this page offers a selection for various platforms: <https://cdelord.fr/pub>.

## Pricing

Ypp is a free and open source software.
But it has a cost. It takes time to develop, maintain and support.

To help Ypp remain free, open source and supported,
users are cordially invited to contribute financially to its development.

<a href='https://liberapay.com/LuaX/donate' target='_blank'><img height='36' style='border:0px;height:36px;' src='https://liberapay.com/assets/widgets/donate.svg' border='0' alt='Donate using Liberapay' /></a>
<a href='https://ko-fi.com/K3K11CD108' target='_blank'><img height='36' style='border:0px;height:36px;' src='https://storage.ko-fi.com/cdn/kofi6.png?v=6' border='0' alt='Buy Me a Coffee at ko-fi.com' /></a>

Feel free to promote Ypp!

## Open source

[ypp] is an Open source software.
Anybody can contribute on [Codeberg] to:

- suggest or add new features
- report or fix bugs
- improve the documentation
- add some nicer examples
- find new usages
- ...

## Installation

Ypp is now part of [LuaX].

## Usage

```
Usage: ypp [-h] [-v] [-a] [-l script] [-e statement] [-D definition]
       [-p path] [-o file] [-t {svg,pdf,png}] [--MT target] [-M name]
       [--MD] [--img path] [--meta path] [-m char] [-s] [-k]
       [<input>] ...

ypp
Yet a PreProcessor

Arguments:
   input                 Input file

Options:
   -h, --help            Show this help message and exit.
   -v                    Show ypp version
   -a                    Force colorization using ANSI codes
   -l script             Execute a Lua script
   -e statement          Execute a Lua statement
   -D definition         Define a Lua variable (-DNAME="string")
   -p path               Add a path to package.path
   -o file               Redirect the output to 'file'
   -t {svg,pdf,png}      Set the default format of generated images
   --MT target           Add `target` to the target list (implies `--MD`)
   -M name               Set the dependency file name (implies `--MD`)
   --MF name
   --MD                  Generate a dependency file
   --img path            Set the path for generated images
   --meta path           Set the path for generated meta image files
   -m char               Set the default macro character (default: '@')
   -s                    Add a blank line separator between all input files
   -k                    Keep original layout

For more information, see https://codeberg.org/cdsoft/luax
```

**Note for Windows users**: since Windows does not support shebangs, `ypp`
shall be explicitly launched with `luax` (e.g.: `luax ypp`). If `ypp` is not
found, it is searched in the installation directory of `luax` or in `$PATH`.

| Option                    | Description                                                       |
| ------------------------- | ----------------------------------------------------------------- |
| `-v`                      | Prints ypp version                                                |
| `-a`                      | Forces message colorization even is not writing to a terminal     |
| `-l module`               | Loads a module or an external Lua script with `require`, the module is stored in the global variable `module` |
| `-l name=module`          | Loads a module or an external Lua script, the module is stored in the global variable `name` |
| `-l _=module`             | Loads a module or an external Lua script, the module is not stored in a global variable |
| `-e stat`                 | Executes a Lua statement `stat` in the ypp Lua interpreter        |
| `-D name=val`             | Defines a Lua variable (shortcut for `-e 'name="val"'`)           |
| `p path`                  | Adds a search path to `package.path`                              |
| `-o file`                 | Redirects the output to `file` instead of the standard output     |
| `-t {svg,pdf,png}`        | Sets the default format of generated images                       |
| `--MT target`             | Adds `target` to the target list (implies `--MD`)                 |
| `-M name`, `--MF name`    | Sets the dependency file name (implies `--MD`)                    |
| `--MD`                    | Generates a dependency file                                       |
| `--img path`              | Sets the path for generated images                                |
| `--meta path`             | Sets the path for generated meta image files                      |
| `-m char`                 | Sets the default macro character (default: '@')                   |
| `-s`                      | Separate files with a blank line                                  |
| `-k`                      | Keep the input file layout (otherwise blank lines are removed)    |

## Documentation

### Macro syntax

Lua expressions and chunks are embedded in the document to process.
Expressions are introduced by `@` and chunks by `@@`.
Several syntaxes are provided.

The first syntax is more generic and can execute any kind of Lua expression or chunk:

- `@(Lua expression)` or `@[===[ Lua expression ]===]`
- `@@(Lua chunk)` or `@@[===[ Lua chunk ]===]`

The second one can be used to read a variable or execute a Lua function with a subset of the Lua grammar:

- `@ident`: get the value of `ident` (which can be a field of a table. E.g. `@math.pi`)
- `@func(...)`, `@func{...}`, `@@func(...)`, `@@func{...}`
- `@func[===[ ... ]===]` or `@@func[===[ ... ]===]`

The expression grammar is:

```
expression ::= <identifier> expr_cont

call_cont ::= '(' well parenthesized substring ')' expr_cont
            | '{' well bracketed substring '}' expr_cont
            | <single quoted string> expr_cont
            | <double quoted string> expr_cont
            | <long string> expr_cont

expr_cont ::= call_cont
            | '[' well bracketed substring ']' expr_cont
            | '.' expression
            | ':' <identifier> call_cont
            | <empty string>
```

And the third one is an assignment to Lua variables:

- `@@var = ...`

The assignment grammar is:

```
assignment ::= <identifier> ( '.' <identifier>
                            | '[' well bracketed expression ']'
                            )*
               '='
               ( <number>
               | 'true' | 'false'
               | '(' well parenthesized substring ')'
               | '{' well bracketed substring '}'
               | <single quoted string>
               | <double quoted string>
               | <long string>
               | expression
               )
```

Note: the number of equal signs in long strings is variable, as in Lua long strings

The Lua code can be delimited with parentheses or long brackets.
The code delimited with parentheses shall only contain well-balanced parentheses.
The long bracket delimiters shall have the same number of equal signs (which can be null),
similarly to Lua literal strings

A macro is just a Lua function. Some macros are predefined by `ypp`. New macros
can be defined by loading Lua scripts (options `-l` and `-e`) or embedded as
Lua chunks.

Expression and chunks can return values. These values are formatted according
to their types:

- `__tostring` method from a custom metatable: if the value has a `__tostring`
  metamethod, it is used to format the value
- arrays (with no `__tostring` metamethod): items are concatenated (one line per item)
- other types are formatted by the default `tostring` function.

For documentation purpose, ypp macros can be disabled with the `q` macro:

```
@q[[
Here, @ has no special meaning.
]]
```

### Document layout

By default, the output document layout is modified by ypp:

1. heading and trailing blank lines are removed.
2. trailing spaces are removed

This is usually a nice way to remove spaces and blank lines around macros.

This can be disabled with the `-k` parameter.

### Examples

#### Lua expression

```
The user's home is @(os.getenv "HOME").

$\sum_{i=0}^100 = @(F.range(100):sum())$
```

#### Lua chunk

```
@@[[
    sum = 0
    for i = 1, 100 do
        sum = sum + i
    end
]]

$\sum_{i=0}^100 = @sum$
```

### Builtin ypp functions

#### `ypp`

- `ypp(s)`: apply the `ypp` preprocessor to a string.
- `ypp.input_file()`: return the name of the current input file.
- `ypp.input_path()`: return the path of the current input file.
- `ypp.input_file(n)`: return the name of the nth input file in the current *include* stack.
- `ypp.input_path(n)`: return the path of the nth input file in the current *include* stack.
- `ypp.output_file`: name of the output file.
- `ypp.find_file(filename)`: return the full path name of `filename` that can be in the current input file directory or in the current directory.
- `ypp.read_file(filename)`: return the content of the file `filename` and adds this file to the dependency file.
- `ypp.macro(c)`: use the character `c` to start Lua expressions instead of `"@"` (and `cc` instead of `"@@"`).

### Builtin ypp modules

#### `atexit`

- `atexit(func)`: execute `func` when the whole output is computed, before actually writing the output.

#### `comment`

- `comment(...)`: returns an empty string (useful for commenting some text)

E.g.:

```
@comment [===[
This paragraph is a comment
and is not part of the output document.
]===]
```

#### `convert`

- `convert(s, [opts])`:
  convert the string `s` from the format `opts.from` to the format `opts.to` and shifts the header levels by `opts.shift`.

This function requires a Pandoc Lua interpreter. The conversion is made by [Pandoc] itself.

The `opts` parameter is optional.
By default Pandoc converts documents from and to Markdown and the header level is not modified.

The `convert` macro can also be called as a curried function (arguments can be swapped). E.g.:

```
@convert {from="csv"} (script.python [===[
# python script that produces a CSV document
]===])
```

Notice that `convert` can be implicitely called by `include` or `script` by giving the appropriate options. E.g.:

```
@script.python {from="csv"} [===[
# python script that produces a CSV document
]===]
```

#### `defer`

- `defer(func, ...)`: emit a unique tag that will later be replaced by the result of `func(...)` if `func` is callable.
- `defer(table, ...)`: emit a unique tag that will later be replaced by the concatenation of `table` (one item per line).

E.g.:

```
@@ N = 0
total = @defer(function() return N end) (should be "2")
...
@@(N = N+1)
@@(N = N+1)
```

#### `doc`

- `doc(filename, [opts])`: extract documentation fragments from the file `filename` (all fragments are concatenated).

  - `opts.pattern` is the Lua pattern used to identify the documentation fragments. The default pattern is `@@@(.-)@@@`.
  - `opts.from` is the format of the documentation fragments (e.g. `"markdown"`, `"rst"`, ...). The default format is Markdown.
  - `opts.to` is the destination format of the documentation (e.g. `"markdown"`, `"rst"`, ...). The default format is Markdown.
  - `opts.shift` is the offset applied to the header levels. The default offset is `0`.
  - `opts.code` extract code (i.e. everything but documentation fragments) in code blocks.
    The code language is given by the filename (if `opts.code==true`) or by `opts.code` if it is a string.
  - `opts.hide` is a Lua pattern used to identify portions of documentations or code to exclude.

The `doc` macro can also be called as a curried function (arguments can be swapped). E.g.:

```
@doc "file.c" {pattern="///(.-)///"}
```

#### `file`

- `f = file(name)`: return a file object that can be used to create files incrementally.
  Files are only saved once ypp succeed
- `f(s)`: add `s` to the file
- `f:ypp(s)`: preprocess and add `s` to the file

#### `image`

- `image(render, ext)(source)`: use the command `render` to produce an image from the source `source` with the format `ext` (`"svg"`, `"png"` or `"pdf"`).
  `image` returns the name of the image (e.g. to point to the image once deployed) and the actual file path (e.g. to embed the image in the final document).

The `render` parameter is a string that defines the command to execute to generate the image.
It contains some parameters:

- `%i` is replaced by the name of the input document (temporary file containing `source`).
- `%o` is replaced by the name of the output image file (generated from a hash of `source`).

Images are generated in a directory given by:

- the directory name given by the `--img` option
- the environment variable `YPP_IMG` if it is defined
- the directory name of the output file if the `-o` option is given
- the `img` directory in the current directory

If `source` starts with a `@` (e.g. `"@filename"`) then the actual image source is read from the file `filename`.

The image link in the output document may have to be different than the
actual path in the file system. This happens when the documents are not
generated in the same path than the source document. Brackets can be used to
specify the part of the path that belongs to the generated image but not to the
link in the output document in `YPP_IMG`.
E.g. if `YPP_IMG=[prefix]path` then images will be generated in `prefix/path`
and the link used in the output document will be `path`.

The file format (extension) must be in `render`, after the `%o` tag (e.g.: `%o.png`).

To avoid useless regenerations, a `.meta` file is created in the same directory than the image.
This file contains image information (source of the image, ypp parameters...).
The image is regenerated only if this information changes.
The `--meta` option can be used to save meta files in a different directory.

If the program requires a specific input file extension, it can be specified in `render`,
after the `%i` tag (e.g.: `%i.xyz`).

Some render commands are predefined.
For each render `X` (which produces images in the default format)
there are 3 other render commands `X.svg`, `X.png` and `X.pdf` which explicitely specify the image format.
They can be used similarly to `image`: `X(source)`.

An optional table can be given before `source` to set some options:

- `X {name="output_name"} (source)` renders `source` and save the image to a file named `output_name`.
  This can help distributing documents with user friendly image names.

- `X {pp=func} (source)` renders `func(source)` instead of `source`.
  E.g.: if `func` is `ypp` then `source` is preprocessed by `ypp` before being rendered.

Image engine | ypp function | Example
-------------|--------------|--------
[Asymptote] | `asy` | `image.asy(source)`
[Blockdiag] | `actdiag` | `image.actdiag(source)`
[Blockdiag] | `blockdiag` | `image.blockdiag(source)`
[Blockdiag] | `nwdiag` | `image.nwdiag(source)`
[Blockdiag] | `packetdiag` | `image.packetdiag(source)`
[Blockdiag] | `rackdiag` | `image.rackdiag(source)`
[Blockdiag] | `seqdiag` | `image.seqdiag(source)`
[Graphviz] | `circo` | `image.circo(source)`
[Graphviz] | `dot` | `image.dot(source)`
[Graphviz] | `fdp` | `image.fdp(source)`
[Graphviz] | `neato` | `image.neato(source)`
[Graphviz] | `osage` | `image.osage(source)`
[Graphviz] | `patchwork` | `image.patchwork(source)`
[Graphviz] | `sfdp` | `image.sfdp(source)`
[Graphviz] | `twopi` | `image.twopi(source)`
[Mermaid] | `mmdc` | `image.mmdc(source)`
[PlantUML] | `plantuml` | `image.plantuml(source)`
[ditaa] | `ditaa` | `image.ditaa(source)`
[figure] | `figure` | `image.figure(source)`
[gnuplot] | `gnuplot` | `image.gnuplot(source)`
[lsvg] | `lsvg` | `image.lsvg(source)`
[octave] | `octave` | `image.octave(source)`

Example:

``` markdown
![ypp image generation example](@image.dot [===[
digraph {
    rankdir=LR;
    input -> ypp -> output
    ypp -> image
}
]===])
```

is rendered as

![ypp image generation example](img/image.svg)

#### `include`

- `include(filename, [opts])`: include the file `filename`.

  - `opts.pattern` is the Lua pattern used to identify the part of the file to include. If the pattern is not given, the whole file is included.
  - `opts.exclude` is the Lua pattern used to identify parts of the file to exclude. If the pattern is not given, the whole file is included.
  - `opts.from` is the format of the input file (e.g. `"markdown"`, `"rst"`, ...). The default format is Markdown.
  - `opts.to` is the destination format (e.g. `"markdown"`, `"rst"`, ...). The default format is Markdown.
  - `opts.shift` is the offset applied to the header levels. The default offset is `0`.

- `include.raw(filename, [opts])`: like `include` but the content of the file is not preprocessed with `ypp`.

The `include` macro can also be called as a curried function (arguments can be swapped). E.g.:

```
@include "file.csv" {from="csv"}
@include {from="csv"} "file.csv"
```

#### `q`

- `q(source)`: return `source` unpreprocessed.
  `q` is used to avoid macro execution in a portion of text.

#### `script`

- `script(cmd)(source)`: execute `cmd` to interpret `source`.
  `source` is first saved to a temporary file which name is added to the command `cmd`.
  If `cmd` contains `%s` then `%s` is replaces by the temporary script name.
  Otherwise the script name is appended to the command.
  An explicit file extension can be given after `%s` for languages that require
  specific file extensions (e.g. `%s.fs` for F#).

`script` also predefines shortcuts for some popular languages:

- `script.bash(source)`: run a script with bash
- `script.bat(source)`: run a script with `command` (DOS/Windows)
- `script.cmd(source)`: run a script with `cmd` (DOS/Windows)
- `script.lua(source)`: run a script with Lua
- `script.python(source)`: run a script with Python
- `script.sh(source)`: run a script with sh
- `script.zsh(source)`: run a script with zsh

Example:

```
$\sum_{i=0}^100 = @script.python "print(sum(range(101)))"$
```

is rendered as
```
$\sum_{i=0}^100 = 5050$
```

#### `when`

- `when(cond)(text)`: emit `text` only if `cond` is true.

E.g.:

```
@when(lang=="en")
[===[
The current language is English.
]===]
```

### LuaX modules

ypp is written in [Lua] and [LuaX].
All Lua and LuaX libraries are available to ypp.

[LuaX] is a Lua interpreter and REPL based on Lua 5.5, augmented with some useful packages.

LuaX comes with a standard Lua interpreter and provides some libraries (embedded
in a single executable, no external dependency required).
Here are some LuaX modules that can be useful in ypp documents:

- [F](../../luax/doc/F.md): functional programming inspired functions
- [fs](../../luax/doc/fs.md): file system management
- [sh](../../luax/doc/sh.md): shell command execution
- [mathx](../../luax/doc/mathx.md): complete math library for Lua
- [imath](../../luax/doc/imath.md): arbitrary precision integer and rational arithmetic library
- [qmath](../../luax/doc/qmath.md): rational number library
- [complex](../../luax/doc/complex.md): math library for complex numbers based on C99
- [crypt](../../luax/doc/crypt.md): cryptography module
- [lpeg](../../luax/doc/lpeg.md): Parsing Expression Grammars For Lua
- [curl](../../luax/doc/curl.md): Simple curl command line interface with HTTP functions
- [serpent](../../luax/doc/serpent.md): Lua serializer and pretty printer
- [cbor](../../luax/doc/cbor.md): pure Lua implementation of the CBOR
- [json](../../luax/doc/json.md): JSON encoder/decoder
- [toml](../../luax/doc/toml.md): a pure Lua TOML parser (tinytoml)
- [tomlx](../../luax/doc/tomlx.md): a layer on top of toml with macros

More information in the [LuaX documentation](../../luax/doc/README.md).

## License

```
Ypp is free software: you can redistribute it and/or modify
it under the terms of the GNU General Public License as published by
the Free Software Foundation, either version 3 of the License, or
(at your option) any later version.

Ypp is distributed in the hope that it will be useful,
but WITHOUT ANY WARRANTY; without even the implied warranty of
MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
GNU General Public License for more details.

You should have received a copy of the GNU General Public License
along with ypp.  If not, see <https://www.gnu.org/licenses/>.

For further information about ypp you can visit
https://codeberg.org/cdsoft/luax
```
