# Install Uso IA on a Mac

[En español](instalar-en-mac.md)

You need macOS 13 (Ventura) or later. The same app runs on Apple chips (M1 and later) and on Intel.

1. Download `UsoIA-Mac.dmg` from the [`resultado-mac`](../../../tree/resultado-mac) branch.
2. Open it and drag **Uso IA** to **Applications**.
3. Open **Uso IA** from Applications. The first time, macOS will stop it with a warning. That's expected (see why below). Close the warning without moving the app to the Trash.
4. Go to the Apple menu, **System Settings**, **Privacy & Security**, and scroll down to **Security**. Next to Uso IA's name click **Open Anyway**, confirm, and enter your Mac's password.

The button is there for about an hour after you try to open the app. If you don't see it, open the app again and look once more. You only do this once. These are [Apple's official steps](https://support.apple.com/guide/mac-help/open-a-mac-app-from-an-unidentified-developer-mh40616/mac).

**You don't need to turn off any of your Mac's protections or paste commands into Terminal.** If a guide asks you to do that for this app, don't.

## Why the warning shows up

Uso IA isn't signed with a paid Apple developer account, so Apple hasn't checked it. That's what the warning says: it can't verify the app. Open it only if you downloaded it from this repository. All the code is here, and `sha256.txt` sits next to the download so you can check that your file is the same one.

## Connect your account

The widget gets its data from Claude Code, Anthropic's official app. If you already use it on that Mac with your account, there's nothing to do. If not, the **Install** or **Connect** button opens Terminal with the official app, and you sign in on Claude's own page. Claude Code keeps the session in your Mac's Keychain. The widget doesn't read it.

GPT shows up if you have Codex with an open session. You can also turn it on in Settings.

## Use it

- **Floating:** drag it anywhere with the mouse.
- **In the menu bar:** pick it in Settings. Click the numbers for details.
- **Menu:** right-click the widget or its icon in the menu bar.
- **Can't find it?** Open Uso IA again from Applications.

## Uninstall

If you turned on **Open at login**, turn it off in Settings. Then choose **Exit** in the menu, move the app to the Trash, and delete the `UsoIA` folder in `~/Library/Application Support`.

## What has been tested

On GitHub's Macs running macOS 15, 26 and 27 (Apple chip) and macOS 15 and 26 (Intel), with the official Claude Code and **made-up data**. On Intel with macOS 26, the **Connect** and **Install** buttons couldn't be tested because of a problem with that test machine. It hasn't been tested yet on an everyday Mac with a real account, or on macOS 13 and 14.
