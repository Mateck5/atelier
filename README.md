# Atelier

<img src="icon.png" width="112" alt="Atelier's icon, a clothes hanger">

Outfits from the clothes you already own.

Scan your clothes with your iPhone, and Atelier puts outfits together for the weather and the occasion. It's free, with no account and no ads, and your photos stay on your phone.

> **Early test version.** Atelier is still being built. Today you can scan clothes and see the cut-outs, but it doesn't suggest outfits yet. See [What works](#what-works).

## Install

You need an iPhone with iOS 26 or later. Add this link under **Sources** in SideStore, AltStore, Flarestore, Feather or LiveContainer:

```
https://raw.githubusercontent.com/Mateck5/atelier/main/apps.json
```

| App | What you get |
|---|---|
| SideStore, AltStore, Flarestore | The app and its widget. Keep the app extensions if you're asked. |
| Feather | The app. The widget depends on your certificate. |
| LiveContainer | The app only, because LiveContainer can't run widgets. |

You can also download `Atelier.ipa` from [Releases](https://github.com/Mateck5/atelier/releases). AltStore PAL isn't supported.

## What works

| Feature | Status |
|---|---|
| Installs and updates through sideloading apps | Works with SideStore |
| Scanning clothes hands-free, with automatic cut-outs | Testing |
| Touching up cut-outs: light, edges, erase and bring back | Testing |
| Showing your clothes on the widget | Planned |
| Recognizing types of clothing | In progress |
| Outfit suggestions by weather and occasion | Planned |
| Building and saving your own outfits | Planned |
| Planning your week | Planned |
| Backup through the Files app | Planned |

## Privacy

Atelier has no server, account, ads or analytics. Your photos, clothes and outfits stay on your phone, except in backups you choose to save. More in [PRIVACY.md](PRIVACY.md).

## Build it yourself

On a Mac with Xcode 26 or later and [XcodeGen](https://github.com/yonaskolb/XcodeGen):

```sh
swift test --package-path Kit   # run the tests
xcodegen                        # create Trial.xcodeproj
open Trial.xcodeproj
```

To run it on your phone, choose your own team in Xcode and change the app ID and app group in `project.yml`, the two `.entitlements` files and `AppGroup.swift`.

| Folder | What's in it |
|---|---|
| `Kit` | The logic, with tests: cutting out clothes, deciding when to take a photo, storage |
| `App` | The iPhone app |
| `Widget` | The home screen widget |
| `scripts` | Packaging the app and updating the source listing |

GitHub Actions builds every change. When the version in `project.yml` goes up, it publishes a release and updates `apps.json`.

## Contributing

Bug reports and ideas are welcome in [Issues](https://github.com/Mateck5/atelier/issues). Please include your iPhone model, iOS version and how you installed the app. Check screenshots for anything personal first, because issues are public.

## License

Copyright (C) 2026 Mateck5. Atelier is free software under the [GNU General Public License, version 3](LICENSE) or, at your option, any later version. It comes with no warranty.

You're welcome to use, study and change it. If you share a copy or a modified version, you must share its source code under the same license.

The name Atelier and the hanger icon aren't covered by that license. Please use a different name and icon for your own version.

**Atelier is free. If someone charged you for it, you can get it here for nothing.**
