# Research: upstream UI skills (emilkowalski/skills)

Written by: st-research

## Round 1

### Scope

The upstream repo https://github.com/emilkowalski/skills at commit 64eb3de (read 2026-11-15), the proposed replacement source for st-ui-ux in issue #120. Source: a clone made 2026-11-30 into the session scratchpad. All cites below are paths in that repo at commit 64eb3deb9a5fbfa041faf783e0bc3fd635872e9c unless marked HEAD.

### Key facts

#### Q1. Is the license MIT, and what is the exact copyright line?

- Yes. `LICENSE:1` is `MIT License`.
- `LICENSE:3` is `Copyright (c) 2026 Emil Kowalski`.
- `LICENSE` has no change between 64eb3de and HEAD cdc447a (`git diff --stat 64eb3de HEAD` does not list it).

#### Q2. Do the five skills exist at that commit, and at what file paths?

All five exist (`git ls-tree -r --name-only 64eb3de`):

| Skill | Files |
| --- | --- |
| emil-design-eng | `skills/emil-design-eng/SKILL.md` (684 lines) |
| mobile-native | `skills/mobile-native/SKILL.md` (314 lines) |
| break-ui | `skills/break-ui/SKILL.md` (177 lines), `skills/break-ui/CATALOG.md` |
| pick-ui-library | `skills/pick-ui-library/SKILL.md` (86 lines) |
| animate-expo | `skills/animate-expo/SKILL.md` (263 lines), `skills/animate-expo/RECIPES.md` |

The `name:` field in each SKILL.md frontmatter (line 2) matches the folder name.

#### Q3. Does pick-ui-library have `disable-model-invocation: true` in its frontmatter?

- Yes. `skills/pick-ui-library/SKILL.md:4` is `disable-model-invocation: true`, inside the frontmatter (lines 1-5).
- None of the other four skills has this key in its frontmatter (lines 1-4 of each hold only `name` and `description`).

#### Q4. Which accessibility rules does each of the five skills hold?

emil-design-eng (`skills/emil-design-eng/SKILL.md`):
- F1. `## Accessibility` section at line 529.
- F2. prefers-reduced-motion (531-553): reduced motion means fewer and gentler animations, not zero. Keep opacity and color transitions. Remove movement and position animations. CSS `@media (prefers-reduced-motion: reduce)` and `useReducedMotion()` examples. The snippet at line 551 has no import. The file uses Motion (`motion/react`, line 163) elsewhere.
- F3. Touch device hover states (555-565): gate hover animations behind `@media (hover: hover) and (pointer: fine)`. Repeated in the review table at line 680.
- Not present: rules on focus, keyboard navigation, ARIA, contrast, screen readers or touch-target size. Line 77 ("Never animate keyboard-initiated actions") is a motion-frequency rule, not a keyboard-access rule.

mobile-native (`skills/mobile-native/SKILL.md`):
- F4. Hard Rule 4 (line 34): never disable zoom. `user-scalable=no` and `maximum-scale=1` are called accessibility failures. Fix the input font size instead.
- F5. Input font size at least 16px to stop iOS focus zoom (lines 46, 100-102), named as the right fix in place of `maximum-scale=1`.
- F6. Long-press selection (191-199): `user-select: none` only on controls. Text that is content must stay selectable. Hard Rule 1 (line 31) calls `user-select: none` on body text a defect.
- F7. Hover gated by capability with `(hover: hover)` / `(pointer: fine)`, not by device sniffing (Hard Rules 2 and 3, lines 32-33, and line 70).
- Not present: prefers-reduced-motion, focus or `:focus-visible`, ARIA, contrast, screen readers, touch-target size. The file removes the tap highlight (`-webkit-tap-highlight-color: transparent`, lines 44, 80, 258) and says nothing about a focus indicator in its place.

break-ui (`skills/break-ui/SKILL.md`, `skills/break-ui/CATALOG.md`):
- F8. Phase 4 checks the worst case at browser zoom 200% or a raised root font size (`SKILL.md:88`), plus 320px width (87) and RTL (89).
- F9. `CATALOG.md:132`: "Browser zoom 200% / large text setting" breaks fixed heights that clip growing text.
- F10. `CATALOG.md:135`: on a touch device, hover-only actions are unreachable.
- Not present: focus, keyboard, ARIA, contrast, screen readers, reduced motion.

pick-ui-library (`skills/pick-ui-library/SKILL.md`):
- F11. Line 32: base-ui listed for "Unstyled, accessible UI components".
- F12. Line 82: a `<div>`-based dropdown or dialog with manual focus handling should be base-ui, "which handles accessibility, focus trapping, and dismissal".
- No other accessibility rule. The file is a library lookup table.

animate-expo (`skills/animate-expo/SKILL.md`, `skills/animate-expo/RECIPES.md`):
- F13. Hard Rule 4 (`SKILL.md:38`): reduced motion ships with the animation, not as a follow-up.
- F14. Section 9 "Reduced motion and accessibility" (`SKILL.md:190-202`): Reanimated `useReducedMotion()` or `ReduceMotion.System`. Fewer and gentler, not zero. Drop translation, scale, parallax and overshoot. Screen transitions become `animation: 'fade'` (also `RECIPES.md:315-316, 332`).
- F15. Text scaling (`SKILL.md:204`): `allowFontScaling` is on by default. Never animate to a hardcoded height. Measure with `onLayout` or animate a transform.
- F16. Touch target (`SKILL.md:167`): 44x44pt minimum (48dp Android). Use `hitSlop` when the visual is smaller (also `RECIPES.md:121`).
- F17. Haptics never the only feedback (`SKILL.md:186`): haptics are off system-wide for many users, so the visual must stand alone.
- Not present: screen reader labels (`accessibilityLabel`, `accessibilityRole`), focus order, contrast.

No skill of the five has a rule on color contrast, ARIA attributes or screen reader labels. This rests on two keyword searches run on all five folders at 64eb3de, not on a full read of every file:
- `accessib|a11y|reduce[d-]?.?motion|screen ?reader|aria|focus|contrast|keyboard|voiceover|talkback|tap target|touch target|hit area|\b44|\b48|prefers-|vestibular|label|semantic|zoom`
- `outline|role=|tabindex|alt=|wcag|disabled|dynamic type|font.?scal|large text|color.?blind|legib`

The second search added no rule. Its hits are `[role="button"]` as a CSS selector in mobile-native (lines 127, 194, 267, 271), disabled actions as a layout case in `break-ui/CATALOG.md:120`, and lines already listed above.

#### Q5. Do any of the five skills hold Flutter rules?

No. `git grep -niI flutter 64eb3de` returns no match in the whole repo, and none at HEAD. The five skills cover web (CSS, React, Framer Motion) and React Native / Expo (animate-expo). A search for `dart` in the five skill folders also returns no match.

#### Q6. Is 64eb3de still on the default branch, and what is the newest commit on it now?

- The default branch is `main` (`git ls-remote --symref origin HEAD` gives `ref: refs/heads/main`), read 2026-11-30.
- 64eb3de is an ancestor of `main` (`git merge-base --is-ancestor 64eb3de HEAD` succeeds). Its full sha is 64eb3deb9a5fbfa041faf783e0bc3fd635872e9c, dated 2026-11-15 13:42:50 +0100, "Add /ask-emil skill to find the right skill for your situation (#52)".
- Newest commit on `main`: cdc447ac47ade70daa931b5134a56f9ba0b26e95, 2026-11-29 18:58:00 +0100, "Package skills as a Claude Code plugin (#56)".
- Two commits after 64eb3de: 3fea8f7 "Recommend Base UI's Drawer for drawers and bottom sheets (#55)" and cdc447a.
- Changes 64eb3de to HEAD among the five skills: only `skills/pick-ui-library/SKILL.md:35`, where "Drawers / bottom sheets" changes from Vaul to Base UI Drawer. Other changed files: `.claude-plugin/icon.png`, `.claude-plugin/marketplace.json`, `.claude-plugin/plugin.json` (new), `README.md`, `skills/gestures/SKILL.md`.

#### Q7. Does animate-expo need Expo itself, or do its rules also work in a bare React Native app? Which packages and APIs does it use?

Packages named in the dependency table (`skills/animate-expo/SKILL.md:84-94`) and in the recipes:

| Package | Expo-owned | Used for | Cites |
| --- | --- | --- | --- |
| `react-native-reanimated` (v4) | No | shared values, `useAnimatedStyle`, `withSpring`, `Easing`, layout animations, `useReducedMotion`, `ReduceMotion` | `SKILL.md:36, 71, 88, 133, 193`, `RECIPES.md:33-37, 92` |
| `react-native-worklets` | No | `scheduleOnRN` (replaces `runOnJS`) | `SKILL.md:156, 235`, `RECIPES.md:39` |
| `react-native-gesture-handler` | No | `Gesture`, `GestureDetector`, `GestureHandlerRootView` | `SKILL.md:89`, `RECIPES.md:18, 38` |
| `react-native` core | No | `Pressable`, `hitSlop`, `pressRetentionOffset`, `RefreshControl`, `StyleSheet`, `allowFontScaling`, `onLayout` | `SKILL.md:77, 166-168, 204`, `RECIPES.md:93` |
| `react-native-keyboard-controller` | No | `KeyboardProvider`, `useReanimatedKeyboardAnimation` | `SKILL.md:78, 92`, `RECIPES.md:259-272` |
| `lottie-react-native` | No | illustration | `SKILL.md:79, 93` |
| `@shopify/react-native-skia` | No | large scenes, drawing | `SKILL.md:80, 94` |
| `expo-router` | Yes | native stack options (`Stack`, `Stack.Screen`, `animation`, `presentation: 'formSheet'` / `'modal'`, `animationMatchesGesture`, `headerLargeTitleEnabled`), `NativeTabs` from `expo-router/unstable-native-tabs`, `Link.Menu` / `Link.Preview` | `SKILL.md:72-76, 90`, `RECIPES.md:20-24, 315-323` |
| `expo-haptics` | Yes | `Haptics.selectionAsync`, `impactAsync`, `notificationAsync` | `SKILL.md:91, 177-180, 188`, `RECIPES.md:40` |

Expo tooling the skill names:
- `npx expo install <package>` for every install (`SKILL.md:84, 210`, `RECIPES.md:10, 13`).
- `babel-preset-expo` sets up the worklets Babel plugin (`SKILL.md:210`, `RECIPES.md:13`).
- The 120fps step is an `app.json` `expo.ios.infoPlist` key, `CADisableMinimumFrameDurationOnPhone` (`SKILL.md:215-220`).
- "Expo Go is not a performance environment" (`SKILL.md:213`).

What the skill says about bare React Native:
- One sentence only, `SKILL.md:210`: "Only a bare RN project without that preset adds the plugin manually, and there it must be last in the list." No other bare-RN path is given. Screen transitions are told to use "Native stack options in Expo Router. Never hand-roll this" (`SKILL.md:72`).
- Reanimated 4 requires the New Architecture (`SKILL.md:212`).

Split in SKILL.md:
- No Expo package in the rule or its sample: the decision order, thread rules, spring and timing tables, gesture rules, press feedback and touch targets (`SKILL.md:161-169`), reduced motion through Reanimated (`SKILL.md:190-202`), text scaling (`SKILL.md:204`).
- Tied to `expo-router`: screen transitions, sheets as screens, native tabs, context menus, large-title headers (`SKILL.md:72-76`).
- Tied to `expo-haptics`: the haptics section (`SKILL.md:171-188`). Its three rules (`SKILL.md:182-186`) are written as rules, but every call in it is from `expo-haptics`.

Split in RECIPES.md, per recipe:
- The shared import block, headed "Imports and constants every recipe below shares" (`RECIPES.md:28-40`), imports `expo-haptics` for all recipes.
- The setup sample puts `<Stack />` in the Expo Router root `_layout` (`RECIPES.md:15-25`).

| Recipe | Line | Expo package called in the recipe |
| --- | --- | --- |
| Press feedback | 87 | none |
| Bottom sheet, drag to dismiss | 125 | `expo-haptics` (`RECIPES.md:152`) |
| Swipe to delete a row | 176 | none |
| Collapsing header on scroll | 212 | none |
| List entrances | 232 | none |
| Keyboard-synced UI | 254 | `expo-router` `<Stack />` inside `KeyboardProvider` (`RECIPES.md:265-268`) |
| Tab / segmented indicator | 282 | `expo-haptics` in text (`RECIPES.md:306`) |
| Screen transitions (Expo Router) | 310 | `expo-router` (`RECIPES.md:315-323`) |
| Toast | 345 | none |
| Firing something once at a threshold | 368 | `expo-haptics` (`RECIPES.md:380`) |

"none" means the recipe body names no `expo-*` package. It still sits under the shared import block that imports `expo-haptics`.

Web facts on Expo packages in a bare app:
- `expo-haptics` docs: "If you are installing this in an existing React Native app, make sure to install `expo` in your project." (https://docs.expo.dev/versions/latest/sdk/haptics/, read 2026-11-30)
- Expo's bare guide installs the `expo` package into an existing React Native app (`npx install-expo-modules`). It says Expo CLI bundling support for the `"main"` field "lets you use the Expo Router library", and warns "Not using Expo CLI for bundling may result in unexpected behavior." (https://docs.expo.dev/bare/installing-expo-modules/, read 2026-11-30)
- The two quotes above came through the WebFetch summary, not from raw page text.
- Not checked: whether `expo-router` runs in an app that uses the React Native CLI bundler with no `expo` package. The two pages above do not say.

### Open questions

- [planner] HEAD changes the pick-ui-library drawer entry (Vaul to Base UI Drawer) after 64eb3de. Which commit to pin is a choice not made here.
- [planner] None of the five skills holds Flutter rules, or rules on contrast, ARIA or screen reader labels. Whether st-ui-ux needs those from another source is not answered here.
- [planner] animate-expo ties screen transitions, sheets, tabs, menus and haptics to `expo-router` and `expo-haptics`. Whether a bare React Native target with no `expo` package can use those parts was not checked past the two Expo doc pages in Q7.

### Commands

git clone -q https://github.com/emilkowalski/skills <scratchpad>/emilskills
git log -1 --format='%H %ci %s'
git rev-parse --abbrev-ref HEAD
git cat-file -t 64eb3de
git merge-base --is-ancestor 64eb3de HEAD
git log --oneline 64eb3de..HEAD
git ls-tree -r --name-only 64eb3de
git symbolic-ref refs/remotes/origin/HEAD
git log -1 --format='%H %ci %s' 64eb3de
git show 64eb3de:LICENSE
git diff --stat 64eb3de HEAD
git show 64eb3de:skills/$s/SKILL.md | sed -n '1,12p' (for s in emil-design-eng mobile-native break-ui pick-ui-library animate-expo)
git show 64eb3de:skills/$s/SKILL.md | wc -l (same five)
git ls-tree -r --name-only 64eb3de -- skills/emil-design-eng skills/mobile-native skills/break-ui skills/pick-ui-library skills/animate-expo
git diff 64eb3de HEAD -- skills/pick-ui-library/SKILL.md
git checkout -q 64eb3de (scratchpad clone only)
grep -rniE 'flutter|dart\b' emil-design-eng mobile-native break-ui pick-ui-library animate-expo
grep -rniE 'flutter' .
grep -rnicE 'accessib|a11y|reduce[d-]?.?motion|screen ?reader|aria|focus|contrast|keyboard|voiceover|talkback|tap target|touch target|44|48|prefers-' emil-design-eng mobile-native break-ui pick-ui-library animate-expo
grep -rniE 'accessib|a11y|reduce[d-]?.?motion|screen ?reader|aria|focus|contrast|keyboard|voiceover|talkback|tap target|touch target|hit area|\b44|\b48|prefers-|vestibular|label|semantic|zoom' emil-design-eng mobile-native break-ui pick-ui-library animate-expo
sed -n '525,570p' emil-design-eng/SKILL.md
grep -niE 'hover|touch|pointer|rtl|direction' emil-design-eng/SKILL.md
sed -n '80,95p' break-ui/SKILL.md
sed -n '125,140p' break-ui/CATALOG.md
sed -n '160,205p' animate-expo/SKILL.md
sed -n '25,40p' mobile-native/SKILL.md
sed -n '185,200p' mobile-native/SKILL.md
grep -niE 'outline|focus-visible|tap-highlight|reduce|motion sick|selectable|content must' mobile-native/SKILL.md animate-expo/RECIPES.md break-ui/*.md
sed -n '28,40p' animate-expo/SKILL.md
sed -n '325,335p' animate-expo/RECIPES.md
sed -n '78,86p' pick-ui-library/SKILL.md
git checkout -q main (scratchpad clone only)
git grep -niI flutter 64eb3de
git grep -niI flutter HEAD
git ls-remote --symref origin HEAD
mkdir -p /home/hyuse/Desktop/stratum/specs/025-ui-skills-swap/research
realpath -m /home/hyuse/Desktop/stratum/specs/025-ui-skills-swap/research/upstream-ui-skills.md
git show 64eb3de:skills/mobile-native/SKILL.md | grep -nE '^[0-9]\. \*\*'
git show 64eb3de:skills/animate-expo/SKILL.md | grep -nE 'Never the only|Text scales'
git show 64eb3de:skills/animate-expo/SKILL.md | grep -nE "expo|from '|import |npx|npm|Stack|router|scheduleOnRN|worklets|babel|Haptics"
git show 64eb3de:skills/animate-expo/RECIPES.md | grep -nE "expo|from '|import |npx|npm|Stack|router|scheduleOnRN|worklets|babel|Haptics"
git show 64eb3de:skills/animate-expo/SKILL.md | sed -n '70,95p;206,224p'
git show 64eb3de:skills/animate-expo/RECIPES.md | sed -n '1,30p'
WebFetch https://docs.expo.dev/versions/latest/sdk/haptics/
WebFetch https://docs.expo.dev/bare/installing-expo-modules/
git show 64eb3de:skills/animate-expo/SKILL.md | grep -nE 'New Architecture|Expo Go|ProMotion|CADisable|RefreshControl|pressRetentionOffset|Three rules|Same frame'
git show 64eb3de:skills/animate-expo/RECIPES.md | grep -nE '^## |Haptics|Stack|expo-router|Link\.|import '
git grep -niE 'outline|role=|tabindex|alt=|wcag|disabled|dynamic type|font.?scal|large text|color.?blind|legib|framer|motion/react' 64eb3de -- skills/emil-design-eng skills/mobile-native skills/break-ui skills/pick-ui-library skills/animate-expo
git show 64eb3de:skills/animate-expo/RECIPES.md | sed -n '28,50p;254,270p;345,367p'
git show 64eb3de:skills/animate-expo/SKILL.md | grep -nE '^### '
