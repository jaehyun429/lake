# Mobile HUD readability

Target: 엄정 Dead Lake, universe 10775366885 / place 79514288026971. Studio loaded cloud version 52. Its 70 active script sources matched Git dbc28d7 (rolling hash 7616050) before editing. Backup: DeadLake_v52_before_mobile_20261220.rbxl.

- Removed the persistent water/jars objective and the long initial difficulty tutorial announcement. Jar progress remains in the top panel.
- Split the tutorial into 12 short messages, five seconds each with at least two seconds between messages. Tutorial messages wait while a note is open or the player is grabbed, and yield to notifications. Pending messages clear when the round leaves Playing.
- Notice banner is smaller and one line. TextScaled was deliberately avoided because it enables wrapping. TextService adjusts font size; the existing locale fitter respects the preinstalled constraint. Existing translations are unchanged; new short tutorial strings have English fallback entries in all locale files.
- Grab heading reduced from 38 to 26; touch mash instruction from 28 to 19. Awareness hint, thoughts, and normal banner hide while the mash panel is visible.
- Effects cover device safe-area insets; all four vignette edges use the shorter screen dimension, and respond to screen-size changes.

Local validation: 54 Luau sources compile, Rojo build passes, StyLua passes for changed Luau sources, locale checks pass, and all 19 existing revive regression checks pass. Studio API access remains disabled; baseline data-store warnings and asset 203785492 mismatch are unrelated.

Do not publish temporary MobileServerTest_TEMP or MobileClientTest_TEMP scripts. Do not restart or shut down live servers. Rojo users must pull the deployed commit before syncing.

Studio iPhone 17 Pro landscape: MOBILE_GRAB_OK (TouchEnabled=true, viewport 750×381, full FX 874×401), heading 26 and mash hint 19; awareness hint and normal banner hidden during mash. MOBILE_LINE_OK: translated short tutorial fits (585×21); MOBILE_ALL_OK. Timing finalized to five seconds shown plus two seconds gap.
