# Notch Terminal

Notch Terminal is a lightweight macOS menu bar app that gives you a terminal at the top of your screen. Its panel aligns with the display notch when available and falls back to the top-center of the screen.

<img width="1470" height="956" alt="Screenshot 2026-12-17 at 19 17 07 (2)" src="https://github.com/user-attachments/assets/f7e1fb26-078f-4688-bde5-bc2886386bbd" />


## Features

- Toggle the terminal with the global shortcut **Control + Option + T**.
- Keep the shell session alive while hiding and reopening the panel.
- Choose small, medium, or large panel sizes in Settings.
- Record a custom global shortcut in Settings.
- Use your configured shell, starting in your home directory.

## Requirements

- macOS 14 or later
- Swift 6.0 or later
- Xcode Command Line Tools

## Build and run


```sh
# Compile the executable
swift build

# Run the tests
swift test

# Build the release app bundle
make app

# Build and open the app
make run
```

`make app` creates `build/NotchTerminal.app` and generates the app icon during packaging. The app runs as a menu bar extra; use the menu bar item or the global shortcut to show the terminal.

To remove build products:

```sh
make clean
```

## Settings

Open **Settings…** from the menu bar menu to change the window size or record a shortcut. A shortcut must include Control, Option, or Command; press Escape while recording to cancel.
