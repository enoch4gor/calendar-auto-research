---
name: calendar-auto-research
version: 2.0.0
description: "Automatically research upcoming calendar events using AI. Scans Apple Calendar, detects unprocessed events, performs web research, and writes results back to event notes. Agent-agnostic — works with Violoop, Claude Code, Openclaw, or any AI agent with CLI access."
metadata:
  requires:
    bins: ["osascript", "bash"]
  platform: macOS
---

# Calendar Auto Research

Automatically monitor a designated Apple Calendar for new events, research them with AI, and write findings back into the event's notes field — so you're always prepared before any meeting.

**Agent-agnostic.** Works with any AI system that can run shell commands and search the web.

## Architecture

```
┌──────────────┐     ┌──────────────┐     ┌───────────────┐     ┌──────────────┐
│  Scheduler   │────▶│  detect.sh   │────▶│  AI Agent     │────▶│  Calendar    │
│  (any)       │     │  (find new   │     │  (research +  │     │  (write back │
│              │     │   events)    │     │   summarize)  │     │   notes)     │
└──────────────┘     └──────────────┘     └───────────────┘     └──────────────┘
     │                                                                   │
     │              Runs every 5 min (or your interval)                  │
     └──────────────────────────────────────────────────────────────────┘
```

**The loop:**
1. Scheduler triggers `detect.sh` on a timer
2. Script finds calendar events without the "researched" marker
3. Output is fed to an AI agent (any agent that can web-search)
4. Agent researches, then writes summary back to the event via osascript
5. Next run: event is now marked, skipped

## Prerequisites

- **macOS** with Apple Calendar
- **bash** + **osascript** (built into macOS)
- **Any ONE of these AI agents** (or similar):
  - [Violoop](https://github.com/anthropics/violoop) — zero-config, built-in scheduler
  - [Claude Code](https://docs.anthropic.com/claude-code) — `claude -p` CLI
  - [Openclaw](https://openclaw.dev) — `openclaw run` CLI
  - Any agent with a CLI interface that accepts a prompt

## Quick Start

### Step 1: Create a Target Calendar

Open Apple Calendar → File → New Calendar → name it **`Start`** (or customize via env var).

Any event you add here will be auto-researched.

### Step 2: Install the Script

```bash
# Clone or copy the files
git clone https://github.com/YOUR_USERNAME/calendar-auto-research.git
cd calendar-auto-research

# Make executable
chmod +x scripts/detect.sh

# Test it
./scripts/detect.sh
```

If you have unprocessed events, output looks like:
```
UID123|||Meeting with John|||2026-05-10 14:00|||discuss partnership###EVENT###
```

Empty output = all events already processed. ✅

### Step 3: Set Up the AI Loop

Choose your platform:

---

#### 🟣 Violoop (easiest — built-in scheduler + AI)

No external wiring needed. Create a hybrid Agenda task:

**Cron:** `*/5 * * * *`
**Type:** hybrid
**Step 1 (command):** `/path/to/scripts/detect.sh`
**Step 2 (generative):** Paste the research prompt from `scripts/research-prompt.md`

That's it. Violoop handles scheduling, AI reasoning, and execution in one loop.

---

#### 🟠 Claude Code (CLI)

Create a wrapper script `run.sh`:

```bash
#!/bin/bash
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
OUTPUT=$("$SCRIPT_DIR/scripts/detect.sh")

if [ -n "$OUTPUT" ]; then
  PROMPT=$(cat "$SCRIPT_DIR/scripts/research-prompt.md")
  echo "$OUTPUT" | claude -p "$PROMPT"
fi
```

Then schedule it:

```bash
# Option A: crontab
crontab -e
# Add this line:
*/5 * * * * /path/to/calendar-auto-research/run.sh >> /tmp/cal-research.log 2>&1

# Option B: launchd (survives sleep/restart)
# See scripts/com.calendar-research.plist
```

---

#### 🔵 Openclaw

```bash
#!/bin/bash
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
OUTPUT=$("$SCRIPT_DIR/scripts/detect.sh")

if [ -n "$OUTPUT" ]; then
  PROMPT=$(cat "$SCRIPT_DIR/scripts/research-prompt.md")
  echo "$OUTPUT" | openclaw run --prompt "$PROMPT"
fi
```

Schedule with cron or launchd (same as above).

---

#### 🟢 Any Other Agent

The pattern is always the same:

```bash
#!/bin/bash
OUTPUT=$(./scripts/detect.sh)
if [ -n "$OUTPUT" ]; then
  echo "$OUTPUT" | YOUR_AGENT_CLI "$(cat scripts/research-prompt.md)"
fi
```

Replace `YOUR_AGENT_CLI` with whatever invoke command your agent uses. As long as it can:
1. Accept a text prompt
2. Run osascript commands
3. Search the web

...it will work.

---

#### ⏰ Scheduling Options (all platforms)

| Method | Pros | Cons |
|--------|------|------|
| **crontab** | Simple, universal | Doesn't run during sleep |
| **launchd** (macOS) | Runs on wake, survives restart | More setup |
| **Violoop Agenda** | Zero-config, integrated AI | Requires Violoop |
| **Manual** | No setup | You have to remember |

**launchd plist** (recommended for macOS — included in `scripts/`):

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>com.calendar-auto-research</string>
    <key>ProgramArguments</key>
    <array>
        <string>/path/to/calendar-auto-research/run.sh</string>
    </array>
    <key>StartInterval</key>
    <integer>300</integer>
    <key>RunAtLoad</key>
    <true/>
    <key>StandardOutPath</key>
    <string>/tmp/cal-research.log</string>
    <key>StandardErrorPath</key>
    <string>/tmp/cal-research-error.log</string>
</dict>
</plist>
```

Install: `cp scripts/com.calendar-research.plist ~/Library/LaunchAgents/ && launchctl load ~/Library/LaunchAgents/com.calendar-research.plist`

---

## Research Prompt

The AI prompt is in `scripts/research-prompt.md`. Here's what it does:

```markdown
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

5. **Notify** (optional): Send a desktop notification confirming completion.

## Rules
- Process exactly ONE event per run (others will be caught next cycle)
- Keep research under 2 minutes
- Do NOT overwrite existing notes — always APPEND
- Verify the osascript write succeeded (exit code 0)
```

## Configuration

### Environment Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `CAL_RESEARCH_CALENDAR` | `Start` | Calendar name in Apple Calendar |
| `CAL_RESEARCH_MARKER` | `AI Research` | Text that marks an event as processed |
| `CAL_RESEARCH_DAYS` | `14` | How many days ahead to scan |

Set them in your shell profile or in the wrapper script:
```bash
export CAL_RESEARCH_CALENDAR="Work Prep"
export CAL_RESEARCH_MARKER="✅ Researched"
```

### Research Depth

Adjust the prompt to control how deep the AI digs:

| Level | Prompt tweak | Use case |
|-------|-------------|----------|
| Light | "1 query, 3 bullets max" | Quick calls |
| Standard | "2-3 queries, key talking points" | Regular meetings |
| Deep | "3-5 queries, full analysis with sources" | Important meetings |

## How Events Are Marked

After research, the event's notes will contain:

```
[Original notes if any]

———— AI Research ————
• Company X raised $50M Series B in March 2026
• Key decision maker: Jane Smith (VP Product)
• Recent product launch: ...
```

The marker text (`AI Research`) in the section header tells `detect.sh` to skip this event on the next scan.

## File Structure

```
calendar-auto-research/
├── SKILL.md                              # This file (skill documentation)
├── README.md                             # GitHub-facing docs
├── scripts/
│   ├── detect.sh                         # Event detection (macOS/osascript)
│   ├── research-prompt.md                # AI prompt template
│   ├── run.sh                            # Wrapper script (for cron/launchd)
│   └── com.calendar-research.plist       # macOS launchd config
└── LICENSE
```

## Adapting to Other Calendar Sources

The detection layer is modular. Swap `detect.sh` for your platform:

| Platform | Calendar Source | Detection Method |
|----------|----------------|-----------------|
| **macOS** | Apple Calendar | `osascript` (included) |
| Linux | GNOME Calendar | Parse `~/.local/share/gnome-calendar/` ICS files |
| Linux | CalDAV server | `curl` + ICS parsing |
| Windows | Outlook | PowerShell `Get-OutlookCalendar` |
| Any | Google Calendar | Google Calendar API + service account |

Output format must match: `UID|||TITLE|||DATE|||NOTES###EVENT###`

PRs welcome for other platform detectors!

## Troubleshooting

| Issue | Cause | Fix |
|-------|-------|-----|
| detect.sh returns empty | All events processed or none in range | Add a new event to target calendar |
| "Calendar not found" | Name mismatch | Check `CAL_RESEARCH_CALENDAR` matches exactly |
| Permission error | macOS privacy | System Settings → Privacy & Security → Automation → allow terminal to control Calendar |
| Agent doesn't run | CLI path wrong | Test `which claude` / `which openclaw` — use full path in cron |
| Research too shallow | Default prompt | Edit `research-prompt.md` for deeper research |
| launchd not triggering | Plist not loaded | `launchctl list | grep calendar` to check |

## License

MIT — use it, fork it, improve it.
