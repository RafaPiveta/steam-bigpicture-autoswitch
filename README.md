# Steam Big Picture Auto Switch

Turn on your controller and Steam goes into Big Picture mode. Turn it off and Steam goes back to the normal desktop view.

A small PowerShell script for Windows, made for couch and TV setups. It runs in the background and needs no extra software.

## Features

- **Controller on, Steam closed:** starts Steam directly in Big Picture.
- **Controller on, Steam open:** switches to Big Picture.
- **Steam opened while the controller is already on:** waits for it to load, then switches to Big Picture.
- **Controller off:** leaves Big Picture, or closes Steam if you prefer.
- **Game running:** nothing interrupts it. The power-off action waits until you quit the game.
- **Starts with Windows**, with no visible window.
- **Optional:** switch the picture to a TV (experimental).

## Requirements

- Windows 10 (version 1809 or later) or Windows 11
- Steam
- A controller in **XInput** (Xbox) mode

Used with the **8BitDo Ultimate 2** on its 2.4 GHz adapter. Other XInput controllers should work too, but have not been tested.

## Installation

1. Download this repository (**Code > Download ZIP**) and extract it.
2. Optional: run `Test.bat` and turn your controller on and off. The window should alternate between `Controller(s) ON` and `No controller detected`.
3. Run `Install.bat`.

If Windows SmartScreen shows a warning, click **More info > Run anyway**. The scripts are plain text, so you can read them first.

No administrator rights are needed. The script is copied to `%LOCALAPPDATA%\BigPictureAutoSwitch`, and a shortcut is added to your Startup folder.

## Configuration

Edit the settings at the top of `BigPictureAutoSwitch.ps1`, then run `Install.bat` again.

| Setting | Default | Description |
|---|---|---|
| `$OnPowerOff` | `'DesktopMode'` | `'DesktopMode'` leaves Big Picture, `'CloseSteam'` exits Steam, `'Nothing'` does nothing |
| `$OffDelaySeconds` | `10` | How long all controllers must be off before the action runs |
| `$SwitchToTV` | `$false` | Uses Windows `DisplaySwitch.exe` to show the picture only on the second screen, and switches back on power-off |

## How it works

The script checks the four XInput slots once per second. It controls Steam with:

- `steam.exe -bigpicture` and `steam.exe -shutdown`
- `steam://open/bigpicture`
- `steam://close/bigpicture`

## Troubleshooting

- **Nothing happens when the controller turns on:** make sure it is in XInput mode, then check with `Test.bat`.
- **`Test.bat` says ON while the controller is off:** your adapter is reporting itself as a controller. Open an issue with a screenshot of the test window.
- **Anything else:** check the log at `%LOCALAPPDATA%\BigPictureAutoSwitch\log.txt`.

## Known limitations

- Any XInput device counts as a controller, including an Xbox pad or a controller plugged in by cable just to charge.
- A controller that turns itself off after being idle also counts as off.
- With `$OnPowerOff = 'Nothing'`, the screen is not switched back from the TV.
- TV switching has not been tested on real hardware. It reacts to the controller, not to the TV being turned on, and it does not change the audio output.
- `steam://close/bigpicture` is not listed in Valve's Steam browser protocol page, so a Steam update could change its behavior.

## Uninstall

Run `Uninstall.bat`.

## License

[MIT](LICENSE)

---

This project is not affiliated with or endorsed by Valve or 8BitDo. Steam is a trademark of Valve Corporation.
