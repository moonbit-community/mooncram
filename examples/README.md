# Example mooncram tests

Run these examples from the repository root:

```sh
moon run . -- test examples
```

## 1. Local `.mbtx` script

Programs run in this document's directory (`examples/`) by default, so
`./hello.mbtx` resolves to `examples/hello.mbtx`.

```mooncram
$ moonx ./hello.mbtx "Moon Bit"
Hello, Moon Bit!
```

## 2. Local executable package

Declare the module name from `moon.mod` on the opening fence, then invoke the
package by its full name. Because mooncram is launched from the repository root,
it builds the root executable package from `./moon.mod` while still running the
command in `examples/`.

```mooncram moonbit-community/mooncram
$ moonx moonbit-community/mooncram --version
0.1.3
```

## 3. Remote Mooncakes tool

Invoke a published tool directly with an exact SemVer coordinate. `moonx`
fetches and caches the package automatically (always using Wasm, even with
`--target native`). Remote fetching shares the per-case timeout with execution.

```mooncram
$ moonx moonbit-community/mooncram@0.0.3 --version
0.0.3
```
