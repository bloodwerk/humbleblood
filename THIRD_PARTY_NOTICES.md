# Third-party notices

## humblebundle-downloader (behavioral reference)

Humbleblood's downloader behavior was designed against the `humblebundle-downloader`
PowerShell project, which is used as a behavioral reference only. No source code from
that project is included in this repository.

Upstream: https://github.com/federico-moran/humblebundle-downloader
Reviewed revision: `967311932649f06d6bb43e9fcecccd460341580c`
License: MIT

```
MIT License

Copyright (c) 2026 Federico Moran

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

## Blood toolchain and standard library

The release binary is built with the Blood compiler and standard library
(https://github.com/anomalyco/blood, pre-alpha, unaudited). The toolchain is a build
dependency and is not redistributed inside humbleblood release archives; consult the
Blood project for its own license terms.
