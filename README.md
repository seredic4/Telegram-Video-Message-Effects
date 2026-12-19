# Effects for Video Messages

Try on a face effect before recording a video message in Telegram for iOS. Change it mid-recording, or hold a favorite and choose **Set as Default** to start the next message with it.

[![Camera preview, effects catalog and Set as Default in Telegram for iOS](Media/preview.jpg)](Media/demo.mp4)

[Watch the demo](Media/demo.mp4) · 45 seconds · 1440 × 1440 · 60 fps

## Try it

1. Open a chat and tap the microphone to switch to video. Tap the mask next to the camera to open the preview. Holding the camera still starts recording immediately.
2. Swipe through the effects or open **Effects** to browse the catalog. You can preview every effect. A star marks collectibles.
3. Press and hold an available effect, then choose **Set as Default**. A green pin marks your choice. Close the camera and open it again to verify the selection.
4. Change effects during recording. Pause to review the message, then continue or send.

## Purchases and gifts

Open a collectible card and choose **Buy** to unlock it for the active account. To test gifting, choose **Gift** and select a second account on this installation. Switch to that account and open the same effect. The recipient can now use it. These actions use local demo data only.

- [Purchase sheet](Sources/submodules/TelegramUI/Components/RoundVideoMaskScreen/Sources/RoundVideoMaskScreen.swift)
- [Recipient selection and local gift message](Sources/submodules/TelegramUI/Sources/Chat/ChatControllerRoundVideoMasks.swift)
- [Collection and receipts](Sources/submodules/TelegramUI/Components/RoundVideoMaskStore/Sources/RoundVideoMaskStore.swift)

## Apply to Telegram for iOS

This is an unofficial client feature built against [Telegram-iOS at 4334a025cf](https://github.com/TelegramMessenger/Telegram-iOS/tree/4334a025cfdfcbf10ed5d98d5f07914797e7c19f). The [complete patch](changes.patch) includes all new files, images, edits to existing files and Bazel targets. [Sources](Sources/submodules) contains readable copies of the new files. Apply the patch only once.

From the root of this repository, on a Mac with Git and Xcode:

```sh
effects="$PWD"
git clone https://github.com/TelegramMessenger/Telegram-iOS.git ../Telegram-iOS-effects
cd ../Telegram-iOS-effects
git checkout --detach 4334a025cfdfcbf10ed5d98d5f07914797e7c19f
git submodule update --init --recursive
git apply --check --whitespace=error "$effects/changes.patch"
git apply --whitespace=error "$effects/changes.patch"
```

Follow the [upstream build instructions](https://github.com/TelegramMessenger/Telegram-iOS/blob/4334a025cfdfcbf10ed5d98d5f07914797e7c19f/README.md) with your own application configuration. The repository contains no signing material, account data or API credentials.

For a simulator build, the camera can use a synthetic face or a local square video with a face in the center. To supply a test clip when launching an installed build:

```sh
SIMCTL_CHILD_ROUND_VIDEO_SOURCE="/absolute/path/to/clip.mp4" \
  xcrun simctl launch --terminate-running-process booted YOUR_BUNDLE_ID
```

## Implementation

- [Camera](Sources/submodules/Camera/CameraNeo/Sources) uses Vision to locate facial landmarks. The scene positions and animates the effects for both the preview and encoded video frames.
- [Picker and catalog](Sources/submodules/TelegramUI/Components/VideoMessageCameraScreen/Sources) handle selection, previews and the default marker. The composer button, recording controls and message integration are in the patch.
- [Effect cards](Sources/submodules/TelegramUI/Components/RoundVideoMaskScreen) and the [local store](Sources/submodules/TelegramUI/Components/RoundVideoMaskStore) handle collectible previews, selections and message badges.

## Verification and scope

Run `./Tests/run.sh` from this repository on macOS with Xcode. It compiles the catalog and store independently and checks all 19 effects, pricing, badge lookup, gift links, purchases, duplicate grants, account isolation and selection precedence.

Run `./Tests/check-patch.sh /path/to/Telegram-iOS` to apply the patch in a temporary Git index, compare the new files with Sources and parse every changed Swift file. The checkout must contain the pinned commit.

The development build was compiled and exercised on an iPhone 18 Pro simulator. The demo uses simulated camera input and a staged conversation, with editing and frame interpolation. The staged conversation, recording controls used by the presenter and language override are excluded from the patch. The app follows the user's language. The exported patch was checked against the pinned revision. A separate full build of that export and physical-device testing are still pending.

Purchases, inventory and gifts are client-side prototypes. Prices and edition counts are sample data. No Stars are charged. A purchase saves an account-specific receipt. A gift creates a local service message and unlocks the effect for the selected profile on this installation only. It does not reach another device. Duplicate grants preserve the first receipt. Production use needs server-side payment, ownership and delivery support. The effect is rendered into the video itself. Interactive badges rely on metadata that other clients may not preserve.

## Credits

Built on [Telegram for iOS](https://github.com/TelegramMessenger/Telegram-iOS). Upstream source and third-party assets retain their respective notices and license terms. The demo uses generated portrait footage and the track *Midwinter Launch Power*.
