#!/usr/bin/env bash
# Regenerates the navigation clips in assets/audio/navigation/ with Azure AI Speech (S0 tier), the
# same voices and terms as the countdown (see assets/audio/countdown/README.md). One file per clip id
# (lib/navigation/navigation_clip.dart); a test keeps the two lists equal.
# Key: AZURE_SPEECH_KEY, or the keychain entry written by:
#   secret-tool store --label="retrail azure speech" service retrail-azure-speech account key
set -euo pipefail

REGION="${AZURE_SPEECH_REGION:-germanywestcentral}"
KEY="${AZURE_SPEECH_KEY:-$(secret-tool lookup service retrail-azure-speech account key)}"
OUT="$(cd "$(dirname "$0")/.." && pwd)/assets/audio/navigation"

synth() { # voice lang file text
  local voice="$1" lang="$2" file="$3" text="$4" tmp
  # Write next to the clip and move it in only when complete, so a failed
  # download never leaves a broken clip behind.
  tmp="$(mktemp "$file.XXXXXX")"
  curl -sSf -o "$tmp" -X POST \
    "https://$REGION.tts.speech.microsoft.com/cognitiveservices/v1" \
    -H "Ocp-Apim-Subscription-Key: $KEY" \
    -H "Content-Type: application/ssml+xml" \
    -H "X-Microsoft-OutputFormat: audio-24khz-96kbitrate-mono-mp3" \
    -H "User-Agent: retrail-tts" \
    --data "<speak version='1.0' xml:lang='$lang'><voice xml:lang='$lang' name='$voice'>$text</voice></speak>" \
    || { rm -f "$tmp"; return 1; }
  mv "$tmp" "$file"
}

mkdir -p "$OUT/de" "$OUT/en"

# id|German|English
CLIPS=(
  'remaining_5000|Noch fünf Kilometer|Five kilometres to go'
  'remaining_9000|Noch neun Kilometer|Nine kilometres to go'
  'remaining_8000|Noch acht Kilometer|Eight kilometres to go'
  'remaining_7000|Noch sieben Kilometer|Seven kilometres to go'
  'remaining_6000|Noch sechs Kilometer|Six kilometres to go'
  'remaining_4000|Noch vier Kilometer|Four kilometres to go'
  'remaining_3000|Noch drei Kilometer|Three kilometres to go'
  'remaining_2000|Noch zwei Kilometer|Two kilometres to go'
  'remaining_1000|Noch ein Kilometer|One kilometre to go'
  'remaining_500|Noch fünfhundert Meter|Five hundred metres to go'
  'remaining_100|Noch hundert Meter|One hundred metres to go'
  'remaining_50|Noch fünfzig Meter|Fifty metres to go'
  'km_left_10|Noch zehn Kilometer|Ten kilometres to go'
  'km_left_15|Noch fünfzehn Kilometer|Fifteen kilometres to go'
  'km_left_20|Noch zwanzig Kilometer|Twenty kilometres to go'
  'km_left_25|Noch fünfundzwanzig Kilometer|Twenty-five kilometres to go'
  'km_left_30|Noch dreißig Kilometer|Thirty kilometres to go'
  'km_left_35|Noch fünfunddreißig Kilometer|Thirty-five kilometres to go'
  'km_left_40|Noch vierzig Kilometer|Forty kilometres to go'
  'km_left_45|Noch fünfundvierzig Kilometer|Forty-five kilometres to go'
  'km_left_50|Noch fünfzig Kilometer|Fifty kilometres to go'
  'finish|Ziel erreicht|Finish reached'
  'level|Gleichauf|Level'
  'ahead_5|Etwa fünf Sekunden schneller|About five seconds faster'
  'ahead_10|Etwa zehn Sekunden schneller|About ten seconds faster'
  'ahead_15|Etwa fünfzehn Sekunden schneller|About fifteen seconds faster'
  'ahead_20|Etwa zwanzig Sekunden schneller|About twenty seconds faster'
  'ahead_25|Etwa fünfundzwanzig Sekunden schneller|About twenty-five seconds faster'
  'ahead_30|Etwa dreißig Sekunden schneller|About thirty seconds faster'
  'ahead_35|Etwa fünfunddreißig Sekunden schneller|About thirty-five seconds faster'
  'ahead_40|Etwa vierzig Sekunden schneller|About forty seconds faster'
  'ahead_45|Etwa fünfundvierzig Sekunden schneller|About forty-five seconds faster'
  'ahead_50|Etwa fünfzig Sekunden schneller|About fifty seconds faster'
  'ahead_55|Etwa fünfundfünfzig Sekunden schneller|About fifty-five seconds faster'
  'ahead_60|Etwa sechzig Sekunden schneller|About sixty seconds faster'
  'ahead_more|Über eine Minute schneller|Over a minute faster'
  'behind_5|Etwa fünf Sekunden langsamer|About five seconds slower'
  'behind_10|Etwa zehn Sekunden langsamer|About ten seconds slower'
  'behind_15|Etwa fünfzehn Sekunden langsamer|About fifteen seconds slower'
  'behind_20|Etwa zwanzig Sekunden langsamer|About twenty seconds slower'
  'behind_25|Etwa fünfundzwanzig Sekunden langsamer|About twenty-five seconds slower'
  'behind_30|Etwa dreißig Sekunden langsamer|About thirty seconds slower'
  'behind_35|Etwa fünfunddreißig Sekunden langsamer|About thirty-five seconds slower'
  'behind_40|Etwa vierzig Sekunden langsamer|About forty seconds slower'
  'behind_45|Etwa fünfundvierzig Sekunden langsamer|About forty-five seconds slower'
  'behind_50|Etwa fünfzig Sekunden langsamer|About fifty seconds slower'
  'behind_55|Etwa fünfundfünfzig Sekunden langsamer|About fifty-five seconds slower'
  'behind_60|Etwa sechzig Sekunden langsamer|About sixty seconds slower'
  'behind_more|Über eine Minute langsamer|Over a minute slower'
  'route_left|Abseits der Strecke|Off route'
  'route_back|Zurück auf der Strecke|Back on route'
  'time_off|Zeitvergleich beendet|Time comparison ended'
  # Turn hints (#193): kind, distance or now
  'turn_slight_left_100|In hundert Metern leicht links|In one hundred metres, slight left'
  'turn_slight_left_50|In fünfzig Metern leicht links|In fifty metres, slight left'
  'turn_slight_left_30|In dreißig Metern leicht links|In thirty metres, slight left'
  'turn_slight_left_now|Jetzt leicht links|Slight left now'
  'turn_left_100|In hundert Metern links|In one hundred metres, turn left'
  'turn_left_50|In fünfzig Metern links|In fifty metres, turn left'
  'turn_left_30|In dreißig Metern links|In thirty metres, turn left'
  'turn_left_now|Jetzt links|Turn left now'
  'turn_sharp_left_100|In hundert Metern scharf links|In one hundred metres, sharp left'
  'turn_sharp_left_50|In fünfzig Metern scharf links|In fifty metres, sharp left'
  'turn_sharp_left_30|In dreißig Metern scharf links|In thirty metres, sharp left'
  'turn_sharp_left_now|Jetzt scharf links|Sharp left now'
  'turn_slight_right_100|In hundert Metern leicht rechts|In one hundred metres, slight right'
  'turn_slight_right_50|In fünfzig Metern leicht rechts|In fifty metres, slight right'
  'turn_slight_right_30|In dreißig Metern leicht rechts|In thirty metres, slight right'
  'turn_slight_right_now|Jetzt leicht rechts|Slight right now'
  'turn_right_100|In hundert Metern rechts|In one hundred metres, turn right'
  'turn_right_50|In fünfzig Metern rechts|In fifty metres, turn right'
  'turn_right_30|In dreißig Metern rechts|In thirty metres, turn right'
  'turn_right_now|Jetzt rechts|Turn right now'
  'turn_sharp_right_100|In hundert Metern scharf rechts|In one hundred metres, sharp right'
  'turn_sharp_right_50|In fünfzig Metern scharf rechts|In fifty metres, sharp right'
  'turn_sharp_right_30|In dreißig Metern scharf rechts|In thirty metres, sharp right'
  'turn_sharp_right_now|Jetzt scharf rechts|Sharp right now'
  'turn_u_turn_100|In hundert Metern wenden|In one hundred metres, make a U-turn'
  'turn_u_turn_50|In fünfzig Metern wenden|In fifty metres, make a U-turn'
  'turn_u_turn_30|In dreißig Metern wenden|In thirty metres, make a U-turn'
  'turn_u_turn_now|Jetzt wenden|Make a U-turn now'
)

for row in "${CLIPS[@]}"; do
  IFS='|' read -r id de en <<<"$row"
  # SKIP_EXISTING=1 only makes the clips that are not there yet.
  if [[ "${SKIP_EXISTING:-}" != 1 || ! -s "$OUT/de/$id.mp3" ]]; then
    synth de-DE-KatjaNeural de-DE "$OUT/de/$id.mp3" "$de"
  fi
  if [[ "${SKIP_EXISTING:-}" != 1 || ! -s "$OUT/en/$id.mp3" ]]; then
    synth en-GB-LibbyNeural en-GB "$OUT/en/$id.mp3" "$en"
  fi
done
echo "Clips written to $OUT"
