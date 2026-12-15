# Lipi Terminal

A lightweight macOS terminal with good Bangla (বাংলা) text rendering. It's a small native Cocoa app that runs `zsh` in a pseudo-terminal and draws the output with [xterm.js](https://github.com/xtermjs/xterm.js) inside a WebKit view.

<img src="assets/icon.png" width="128" alt="Lipi Terminal icon">

## Build

Requires macOS with the Xcode Command Line Tools (`xcode-select --install`).

```sh
./build.sh            # builds build/Lipi Terminal.app
./build.sh --install  # builds and copies it to ~/Applications
```

## Layout

| Path | What |
|------|------|
| `src/main.m` | Native app: window, WebKit view, `forkpty` + `zsh` bridge |
| `src/index.html`, `src/main.js` | Terminal page wiring xterm.js to the native side |
| `vendor/xterm/` | Bundled xterm.js (MIT, see its LICENSE) |
| `assets/` | `Info.plist`, app icon |

## Author

**Iabur Rahman** ([@iabur](https://github.com/iabur))

## License

[MIT](LICENSE) © 2026 Iabur Rahman. The bundled xterm.js is MIT-licensed by its authors (see `vendor/xterm/LICENSE`).
