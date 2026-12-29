# LinwoodX

**LinwoodX** is the merged successor of **GestaltX 1.2.4** + **YumEdit 3.0.0**
with a new, complete **iOS 27 "Siri AI (Beta)" (Linwood/Campo) enablement
pipeline**.

GPL-3.0 — built on GestaltX (huamidev), YumEdit (H4CNPE), and the published
findings of Project Linwood (iOS 27 Siri AI gate reverse engineering).

## What's new: the Siri AI (Beta) pipeline

The older tools flip the MobileGestalt layer only — that unlocks the **iOS 18–26
"Apple Intelligence"** toggle but NOT the iOS 27 Siri AI beta, which is gated by
**eligibilityd**. LinwoodX ships the full stack (see `Linwood/`):

| layer | what it does | on-device? |
|---|---|---|
| MobileGestalt patch (`LinwoodGestaltProfile`) | `generative-model-systems`=1, `SiriMode`=2, region LL/US | ✅ in-app (worse_query / splork-hotd0g routes, same stack as GestaltX/YumEdit) |
| eligibility override archive (`EligibilityOverride` NSKeyedArchiver) | domains 96→4(+LinwoodCtx 2), 122→4, 155→4 into eligibilityd's `NeverRestore/eligibility_overrides.data` | payload generated in-app; delivered via the companion host restore (USB) — the only proven route on iOS 27 release builds |
| vault plists (`LinwoodVault`) | forced answers in `/var/db/os_eligibility/eligibility.plist` + `/var/db/eligibilityd/eligibility.plist` | companion restore |
| forced input overrides (`LinwoodInputOverrides`) | `eligibility_input_overrides.plist` (iOS 27+) — the embedded policy then computes eligible itself | companion restore / VM pipeline |
| user opt-in (`LinwoodUserSetting`) | `com.apple.assistant.backedup` ⇒ Linwood capability bit 0x20 | pref generated in-app |
| staged asset assistant | `ProductType`=iPhone16,1 during the ~2.8GB FM-model download, one-tap Face-ID-safe revert | ✅ in-app |
| live status (`LinwoodVerifier`) | MGCopyAnswer + `os_eligibility_get_domain_answer` per-domain answers | ✅ in-app (read-only, works on any signed install) |

Per-feature unlock after eligibility passes: new Siri app (Campo), Writing
Tools, Image Playground, photo Clean-Up/visual understanding, Genmoji, App
Actions, personal context — Apple delivers assets automatically once the gates
answer eligible (en-US Siri + non-EU/non-CN required; server-side waitlist and
iOS 27.3+ usage limits remain Apple-controlled).

## Feature parity

- [x] GestaltX: all capability presets (Display/Device/iPad/Intelligence/Advanced),
      region + model presets, plist import/export, artwork + launch artwork,
      wallpaper packs (VideoCAML), dialer themer, NeoSpring, app sounds,
      device console + pairing, share extension, backups + restore,
      `linwoodx://` URL scheme (was `gestaltx://`)
- [x] YumEdit: exploit-route switcher (bad_query / worse_query / splork-hotd0g),
      older-device AI two-stage spoof flow, iPadOS mode, HWModelStr/ProductTypeDesc
      sets, CacheData byte patches, external display, respring, presets,
      original-identity restore
- [x] NEW Linwood pipeline (above)

## Building

```bash
brew install xcodegen
xcodegen
xcodebuild -project LinwoodX.xcodeproj -scheme LinwoodX -configuration Release \
  -destination 'generic/platform=iOS' archive -archivePath build/LinwoodX.xcarchive \
  CODE_SIGNING_ALLOWED=NO
# Package Payload/LinwoodX.app → LinwoodX-unsigned.ipa, then sideload-sign with
# your own provisioning (the app needs ONE provisioned App Group; replace
# group.com.linwoodx.app in LinwoodX.entitlements with your own before signing).
```

CI: `.github/workflows/build.yml` produces `LinwoodX-unsigned.ipa` on every tag.

## Companion host tool

`tools/host/linwood_restore.py` — performs the protective mobilebackup2 restore
delivering `eligibility_overrides.data` into eligibilityd's container (requires
a GoldenNugget checkout as engine + pymobiledevice3; runbook inside). Find My
off + backup encryption off required during the restore; re-enable after.

## Credits & licenses

- GestaltX — huamidev (GPL-3.0)
- YumEdit — H4CNPE (GPL)
- Project Linwood — mattisklein (research + override archives)
- GoldenNugget — protective restore engine (GPL)
- hotd0g / worse_query / bad_query research — respective authors (see THIRD_PARTY_NOTICES.md)
