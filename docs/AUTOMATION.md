# Automation

Belay can be told to hold and to let go from outside its own window: by a
Shortcuts action, by a `belay://` link, and by the `belay` command, which is
that link with a shell around it. All three do what the mode picker in the
panel does and nothing more, so an automation cannot put Belay in a state its
own interface does not show and undo, and the battery guard and the other
safety releases apply to it unchanged.

## The two verbs

| Verb | What it does |
|---|---|
| hold | Switches to Always on. With a duration, the hold ends by itself and Belay returns to Auto. Without one it lasts until released. |
| release | Returns to Auto: awake only while an agent is working. |

A timed hold asked for from outside returns the mode to Auto when its time
runs out, because a script that asked for half an hour did not ask for the
picker to stay moved. A hold the user has since changed in the panel is theirs
and is left alone. If Belay is already in Always on with no timer, a timed
request changes nothing: the user's own choice is the longer one.

## Shortcuts

Three actions appear under Belay in the Shortcuts app, in both builds:

- **Keep Mac Awake**, with an optional duration.
- **Let Mac Sleep**.
- **Is Belay Keeping Mac Awake**, which returns true or false.

Shortcuts starts Belay if it is not running.

## Links

```
belay://hold
belay://hold?for=30m
belay://hold?minutes=30
belay://release
```

`for` takes `90s`, `30m`, `2h`, or a bare number of minutes. A duration that
does not parse makes the whole link no command at all; it never becomes a hold
with no end. A link is something a web page can offer too, so a duration given
this way is clamped to between one minute and twenty-four hours, and the
browser asks before it opens Belay.

## The command

The app carries a small shell script at `Contents/Resources/belay`.
Settings ▸ General ▸ Automation copies the one line that links it into
`/usr/local/bin`; Belay does not write outside its own folders by itself.

```bash
belay hold 45m     # keep awake for 45 minutes
belay hold         # keep awake until released
belay release      # back to Auto
belay status       # prints "holding" or "idle", exit code 0 or 1
```

`status` reads the system's own list of power assertions (`pmset -g
assertions`), the same check the README offers a sceptic, so it answers for
what the Mac is actually doing and not for what Belay believes.

An agent can use it the same way a person does: `belay hold 2h` at the start
of a long job and `belay release` at the end.
