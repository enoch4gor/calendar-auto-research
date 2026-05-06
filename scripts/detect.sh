#!/bin/bash
# detect.sh — Detect unprocessed calendar events in Apple Calendar
# Part of: calendar-auto-research skill
#
# Scans a target calendar for events that haven't been researched yet.
# An event is "unprocessed" if its notes/description does NOT contain the marker text.
#
# Output format (one per event, concatenated):
#   UID|||TITLE|||DATE|||NOTES###EVENT###
#
# Returns empty string if all events are already processed.
#
# Environment variables:
#   CAL_RESEARCH_CALENDAR  — Calendar name to scan (default: "Start")
#   CAL_RESEARCH_MARKER    — Marker text indicating processed (default: "Violoop 调研结果")

CALENDAR_NAME="${CAL_RESEARCH_CALENDAR:-Start}"
MARKER="${CAL_RESEARCH_MARKER:-AI Research}"

osascript -e "
set output to \"\"
set marker to \"${MARKER}\"
tell application \"Calendar\"
  repeat with cal in calendars
    if name of cal is \"${CALENDAR_NAME}\" then
      set evts to (every event of cal)
      repeat with evt in evts
        set evtNotes to \"\"
        try
          set evtNotes to description of evt
        end try
        if evtNotes does not contain marker then
          set evtTitle to summary of evt
          set evtUID to uid of evt
          set evtStart to \"\"
          try
            set evtStart to start date of evt as string
          end try
          if evtStart is not \"\" then
            set output to output & evtUID & \"|||\" & evtTitle & \"|||\" & evtStart & \"|||\" & evtNotes & \"###EVENT###\"
          end if
        end if
      end repeat
    end if
  end repeat
end tell
return output
" 2>/dev/null
