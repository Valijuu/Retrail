# Navigation clips

Spoken cues of the navigation announcements (#166): the remaining distance, the time against the best
ride, route left and back, the finish and the end of the time comparison. One file per clip id of
`lib/navigation/navigation_clip.dart`, in `de` and `en` (34 each).

Same source, voices, licence terms and disclosure as the countdown clips: see
`../countdown/README.md`.

- **Regenerate:** `tool/generate_navigation_clips.sh` (needs the key in the keychain or in
  `AZURE_SPEECH_KEY`, paid tier S0 only). Do not commit a key.
- **Texts** are in that script (one row per clip). A test checks that every clip id has its file in both
  languages.
