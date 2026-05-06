You are processing calendar event detection output.

## Input Format
Events are formatted as: UID|||TITLE|||DATE|||NOTES###EVENT###
Multiple events may be present; process the ONE closest to now.

## If Input is Empty
Reply "No new events." and stop.

## If Events Found

1. **Select**: Pick the event with the nearest upcoming date.
2. **Research**: Perform 2-3 web searches based on the event title and notes.
   - If notes are empty, infer intent from the title.
   - Look for: who/what the meeting is about, recent news, talking points.
3. **Summarize**: Write a concise research brief (bullet points, in the event's language).
4. **Write back**: Use this osascript to append findings to the event:

```bash
osascript -e '
tell application "Calendar"
  set targetCal to first calendar whose name is "YOUR_CALENDAR_NAME"
  set targetEvent to (first event of targetCal whose uid is "EVENT_UID")
  set existingNotes to ""
  try
    set existingNotes to description of targetEvent
  end try
  set description of targetEvent to existingNotes & "

———— AI Research ————
YOUR_RESEARCH_SUMMARY_HERE"
end tell'
```

Replace:
- `YOUR_CALENDAR_NAME` with the target calendar (default: `Start`, or read from `$CAL_RESEARCH_CALENDAR`)
- `EVENT_UID` with the UID from the detection output
- `YOUR_RESEARCH_SUMMARY_HERE` with your bullet-point findings

5. **Notify** (optional): Send a desktop notification confirming completion.

## Rules
- Process exactly ONE event per run (others will be caught next cycle)
- Keep research under 2 minutes
- Do NOT overwrite existing notes — always APPEND
- Verify the osascript write succeeded (exit code 0)
- Use the same language as the event title/notes for the summary
