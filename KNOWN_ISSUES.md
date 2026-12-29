# LinwoodX — integration notes & known issues

This tree merges two independently-developed SwiftUI apps plus a new module.
First compile will surface integration friction; the expected list:

1. **Duplicate types**: both apps define `AboutView.swift`, `Console`-style
   views, `DeviceNames`/localization helpers. Files grafted from YumEdit are in
   the same target as GestaltX sources — rename colliding types
   (e.g. `YumAboutView`, `YumConsoleView`) or delete the redundant duplicate
   (GestaltX's implementations are the base).
2. **Exploit route enums**: YumEdit's `ExploitAccess` routes (0=bad_query,
   1=worse_query, 2=hotd0g) vs GestaltX's `GXAccessRoute`. `ExploitMethodView`
   should drive `GXCustomizationAccess.selectAccessRoute()` (GestaltX unified
   router) — keep YumEdit's direct handle path for iOS 27.3+ splork.
3. **Bridging header**: `LinwoodX-Bridging-Header.h` includes both stacks;
   ensure bad_query.c / worse_query.m / pathleak.m / Hotd0gShim.m compile with
   the GestaltX `GXHotd0gAccess` (they were written against YumEdit's own
   Hotd0gShim — both are included; if symbols clash, prefer GestaltX's GX* layer
   and keep YumEdit's files behind `#if YUM_EXPERIMENTAL`).
4. **App Group**: `LinwoodX.entitlements` uses `group.com.linwoodx.app` — replace
   with YOUR provisioned group before signing; both apps refuse to touch
   LiveContainer-style protected groups.
5. **Localization**: GestaltX ships 14 .lproj, YumEdit 26 — merged under
   `localization/`; string catalogs may need namespace prefixes (`GX`, `Yum`).
6. **Share extension**: bundle id must remain the app's + `.share` suffix with
   a matching App Group for handoff (already set in project.yml).
7. **LinwoodView → GestaltManager**: uses `manager.linwoodPatch` staging added
   in this fork (`GestaltManager.swift` marked LINWOOD comments) + `apply()`.
   The removal-staging path uses NSNull values (converted to `doc.set(nil)`).
8. **Swift version**: built for Swift 5.10 / iOS 26 SDK; YumEdit files may carry
   older concurrency annotations — fix at compile.

Everything else (payload formats, generators, entitlements union, CI) is
self-contained and unit-checkable without a device.
