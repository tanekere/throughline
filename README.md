# Throughline

Project tracking for [SilverBullet](https://silverbullet.md), kept in plain
markdown. Tasks, projects and the notes you write while working stay in your
pages, and Throughline gives you three views over them: a board per project, an
overview of all projects, and a list of what to do next.

![The projects overview](docs/projects.png)

Throughline is alpha software. Everything described here works, but names,
settings and page formats may still change between versions. The
[changelog](CHANGELOG.md) says what changed.

It needs SilverBullet 3.0.1 or later. It is one library page of Space Lua and
Space Style, with no plug and nothing to build, and a page of instructions for
[an AI](#working-with-an-ai).

## Install

You need SilverBullet 3.0.1 or later, and a space you can write to.

1. Open the command palette (Ctrl+/ or Cmd+/) and run **Library: Install**.
2. Paste this address and press Enter:

   ```
   ghr:tanekere/throughline/Throughline.md
   ```

3. SilverBullet creates the pages `Library/tanekere/Throughline` and
   `Library/tanekere/Throughline-Skill`. Run
   **System: Reload** (or reload the browser tab) so the library loads.
4. Check it worked: the command palette now lists commands starting with
   `Throughline:`, and Configuration: Open has a Throughline section.

`ghr:` is SilverBullet's address for GitHub releases. It installs
`Throughline.md` from the latest full release and skips pre-releases.

Then put the two overview widgets on a page, your index for example:

```markdown
${throughline.projects()}

${throughline.focus()}
```

### Updating

SilverBullet never updates a library by itself. Run **Workbench: Libraries**
(or **Library: Manager**) to open the Libraries tab of the Workbench, where
Throughline is listed under Installed with its `ghr:` address. Press
**Check for updates** to see whether a newer release is out, and
**Update all** (or run **Library: Update All**) to install it, then reload.
Only full releases are installed.

If you had copied Throughline into your space by hand, or installed it under a
different page name, delete that older page under `Library/` after installing,
so only one copy loads.

### Installing by hand

Download `Throughline.md` and `Throughline-Skill.md` from the
[latest release](https://github.com/tanekere/throughline/releases/latest), save
both in your space under `Library/tanekere/`, and reload. If you saved only
`Throughline.md`, everything works except that an AI does not get the rules;
save the second page next to it. A copy made this way still updates through the
Libraries tab, because the page carries its `ghr:` address.

### Removing

Run **Library: Manager** and remove Throughline, or delete the pages
`Library/tanekere/Throughline` and `Library/tanekere/Throughline-Skill`, then
reload. Your tasks, projects and task pages
stay as they are: they are plain markdown. Settings you saved stay in
`Library/Config` until you remove them.

## Getting started

The library page itself has a quick tutorial: open
`Library/tanekere/Throughline` in your space, or read it in
[Throughline.md](Throughline.md#quick-tutorial). It walks through a main page
with the overview, a project, its tasks and their dates. In short:

1. Run `Throughline: New project` and call it "Website". You get
   `Projects/Website`, with a board, a `## Tasks` heading and a `## Updates`
   heading.
2. Write tasks anywhere, as ordinary markdown, and link the project:
   `- [ ] write the about page [[Projects/Website]] [due: 2026-11-01]`.
   `/due`, `/scheduled`, `/repeat`, `/progress` and `/blocked` write those attributes
   for you. A link to a heading of the project's page, `[[Projects/Website#Goals]]`,
   does too. Of the attributes only `[project: [[Projects/Website]]]` says where a
   task belongs, once it has a page of its own; a link in the task's text goes first.
3. **`/task` is the preferred way to create a task.** Type it on any line, empty
   or not: the line becomes a task, the task moves to a page of its own, and a
   link to it takes its place. The New task button on a board does the same
   with the mouse.
4. Open the project. Its tasks are on the board.
5. Once a week or so, run `Throughline: Post update` to say how the project is
   going. The overview shows the latest health on the project's card.

Working from the keyboard? [KEYBOARD.md](KEYBOARD.md) has every key, command
and slash command, vim mode included.

## How it works

**A task is a markdown task.** `- [DOING] rerun the load test [due: 2026-10-25]`
works anywhere in your space. SilverBullet indexes it; Throughline reads the
index.

**A task page is a task with room.** When a task needs notes, data or
subtasks, it gets a page in `Tasks/`. The first task on that page is the task;
the rest of the page is its notebook. A task page belongs to the project its
task links to. That first line is plain text, with an icon for its state. With the
cursor at the start of the line, at the list marker, the state shows as
`[BLOCKED]` instead; in a numbered list it always does. The **Edit task** button
above the page opens the same editing panel as a projection's icon. In the task's
title on boards and lists, a link shows by its alias or, without one, by the last
part of its name. A link to a project without an alias is left out, and so is an
embed such as `![[shot.png]]`.

**A projection is a link to a task page.** On every other page the task
appears as a plain link, `- [[Tasks/rerun-load-test|rerun the load test]]`, drawn
with the task's current state and, when it has one, its due date. Click the
text to open the page. Click the icon or the date to edit the task without
leaving the list:

![Editing a task from the task list](docs/task-popover-dark.png)

Pick a state, set the due and scheduled dates with the calendar, make it repeat, choose the
task it is blocked by, or drag Progress. Every change is written to the task
page at once, a date you type when you leave the field or press Enter, and the board on the same page follows. A change written to
another page than the one you are on says what it did, with an Undo button for
a few seconds (`"Write the brief" moved to Doing · Undo`). For 30 seconds,
Throughline: Undo (`Ctrl+.` `z`) undoes the last such change, also after the
notification is gone; on the page you are on, Ctrl+Z undoes it. A change that could not be written is outlined in red on the control you
used, which says why. A task's progress is its share of done subtasks until
you set it yourself; × goes back to that. The subtasks are those nested under the
task: other lists on its page are notes. Cancelled subtasks are left out, and
a subtask promoted to a page of its own still counts. A subtask with a `done:`
attribute, `[done: 2026-12-01]`, counts as done, as such a task does on the board. Blocked by is written as
`[blockedBy: [[Tasks/…]]]` on the task's line, and the board and the Focus list
show the blocking task's name, struck through once that task is finished.

**A project is a page tagged `#project`.** Its `status:` frontmatter says
where it stands: `active`, `planned`, `paused`, `idea`, `done` or `dropped`. A
page without `status:` counts as active. Throughline gives project pages an
icon, and hides SilverBullet's Linked Tasks and Linked Mentions panels on
them, since the board replaces those. The Project icon setting takes the name
of any [Lucide icon](https://lucide.dev/icons/) and changes nothing else. A
page's own icon wins.

## States

| Markdown | Icon | Category | Board column |
| --- | --- | --- | --- |
| `[ ]` | checkbox | planned | To do |
| `[BACKLOG]` | dashed circle | backlog | To do |
| `[DOING]` | ring filling clockwise | active | Doing |
| `[WAITING]` | clock | held | On hold |
| `[BLOCKED]` | traffic cone | held | On hold |
| `[x]` | ticked box | done | Done |
| `[CANCELLED]` | no-entry sign | cancelled | Done |

To change a state, type it: put the cursor inside the brackets, and
SilverBullet lists the states as you type. A click on a state only places the
cursor, and SilverBullet's own ▾ state menu is hidden, so neither gets in the
way of editing. With the mouse, use a projection's icon or a task page's Edit
task button. Throughline acts on the category, never on the state's name. A state you
add, say `[REVIEW]` in the active category, shows up under Doing in the Focus
list with no other setup. See [Settings](#settings).

## The board

```markdown
${throughline.board()}
```

Put this on a project page, with an empty line or some text above it: on the
first line after the frontmatter the page opens with the board's source, as the
text cursor is there. There is one column per open state, with Planned
and Backlog sharing To do and Waiting and Blocked sharing On hold, and a folded
Done column. Each card is one of the project's task pages. Expand a card to change its state and set
its dates, its blocker and its progress; View full task opens the task page with
its notes and subtasks. A closed card's title shows at most two lines; open, the
card shows it in full.

![A project board](docs/board.png)

New task, at the end of the To do column, asks for the task and creates its
task page, linked to the project. Hide backlog, in the To do column's header,
hides backlog tasks on every board; your browser remembers the choice.

A task that you finish or cancel here, or anywhere else with Throughline, gets the
day in the same change: `[completed: 2026-12-28]` or `[cancelled: 2026-12-28]`.
Opening it again takes that off. The Done column shows the last one first; tasks
without a date follow. A state you type yourself, or tick with SilverBullet's
checkbox, gets no date. You can write it by hand, and `[done: 2026-12-28]` counts too.

### Recurring tasks

Set Repeat in the task panel or in an open card, or type `/repeat`:
`- [ ] weekly review [due: 2026-12-28] [repeat: weekly]`. It takes `daily`, `weekly`,
`monthly`, `yearly`, or a number of days, weeks, months or years: `3d`, `2w`, `6m`, `1y`.

When you finish such a task with Throughline, it does not close. In one change, which
Undo takes back whole:

- it is planned again, `[ ]`;
- its due and scheduled dates move by whole intervals until the due date (or the
  scheduled one, without a due date) is after today. Without a date it gets a due date.
  The 31st becomes the last day of a shorter month, and `[repeatDay: 31]` remembers it
  for the next one. A date that cannot be read, such as `[due: next friday]`, stays as
  you wrote it;
- `[lastCompleted: <today>]` is written, which "done this week" counts too;
- its progress is cleared and its finished subtasks are open again. Cancelled ones, and
  subtasks with a page of their own, stay as they are.

Cancelling the task ends the series; opening it again goes on with it. A task you
finish by typing the state, or with SilverBullet's checkbox, does not repeat. When
the interval cannot be read the task closes, and a notification says so.

### Unreadable values

A date or progress that Throughline cannot read, such as `[due: next week]` or
`[progress: half]`, shows on the card as you wrote it, underlined, and its
tooltip says why; Focus does the same for dates. Such a task counts as having no
date. `[due: 2026-12-25 14:00]` counts for its day and `[progress: 60%]` as 60.
What you wrote stays until you set another value.

### Moving cards

Drag a card to another column to change its state, or between cards to reorder
it. A state changed anywhere else on the page, in the task list for example,
moves the card at once. A board wider than the page scrolls sideways, and stays where
you scrolled it when it is drawn again.

The board's order lives in the project page. Cards follow the order in which
the page lists its projections, usually under `## Tasks`, and dragging a card
rewrites that list (an open card by its top part). Task pages the list leaves out follow, earliest due first. A
card dropped among those is added to the list with the ones above it, so that it
stays there. The Done column has an order of its own, so a card dropped there leaves the list as it is. In a numbered list the added line gets a number.

A task page made by hand, or by another program, can link to the project
without being in its list. The board then says so underneath, "2 not in the
list": press it to add them to the end of the list, in the order the board
shows them, with an Undo button for a few seconds. Finished tasks are not
counted. A link in an update, under `## Updates` or a dated heading with a
health, does not make a task listed or give its card a place, and dragging never
moves it.

The same goes for a note that starts with a link to a task and says more, such as
`- [[Tasks/rerun-load-test]] waits for Bob`, and for what is nested under it. Only
under a `## Tasks` heading does such a line list the task. A project link, attributes,
an anchor (`$name`), a comment or a full stop after the link are no text. When several
lines name a task, its place is the first one under `## Tasks` with only the link, else
the first one there that says more, else the first one elsewhere with only the link.
Dragging moves only that line. Moved out of `## Tasks`, a line that says more goes
under a new line with only the link.

A task in a state that is not in the [settings](#settings), such as `[doing]`
or `[IN PROGRESS]`, shows in the column of the first planned state, To do, with
the state as written on its card, and counts there in the projects overview.
Nothing is changed on its page until you drag the card to another column or
pick a state on it. Reordering it within its column keeps the state.

A board can show another project, so it can sit on any page:

```markdown
${throughline.board("Projects/Website")}
```

| Argument | Values |
| --- | --- |
| `project` | a project page's full name; leave it out for the page the board is on |

New task and dragging write to that project's page, not the page the board is
on.

## Projects overview

```markdown
${throughline.projects()}
```

Every project as a card, grouped by status: Active, Planned, Paused, Idea. Done
and Dropped stay hidden until you press Show completed, or name them in the
`status` option below. A card shows the
project's health, the share of its tasks that are done, and how many tasks sit
in each board column.

Click a card anywhere except its name to open its numbers: the latest update,
the status (which you can change there), overdue and upcoming tasks, the next
due date, tasks done this week and in the last four weeks, time logged and last activity.
Closed, the card says "3 done this week" when there are any; weeks start on Monday and
cancelled tasks do not count. Click the name to open the project.

![An expanded project card](docs/project-card.png)

If the page holding the overview links to projects, the cards follow that
order. Otherwise they sort by next due date.

The overview takes two options:

```markdown
${throughline.projects { status = { "active", "planned" } }}
${throughline.projects { showCompleted = true }}
```

| Key | Values |
| --- | --- |
| `status` | a status, such as `"paused"`, or a list of them; only those sections show. The names and the labels from [the project statuses](#settings) both work. With Done or Dropped among them, completed projects show from the start |
| `showCompleted` | `true` shows Done and Dropped when the page opens, until you press Hide completed; this browser remembers that choice |

### Updates and health

A project's health comes from its newest dated update:

```markdown
## Updates

### 2026-10-19 [health: at-risk]
Printer delivery slipped a week; the office setup waits on it.
```

Health is `on-track`, `at-risk` or `off-track`. `Throughline: Post update`
writes the heading for you. An active project whose newest update is more than
7 days old shows its health as stale, with a hollow dot; after 14 days the card
says Update missing.

### Time

Any list item or task that links to a project can carry a duration:

```markdown
- about page [[Projects/Website]] [time: 2h30m]
```

Write hours and minutes, such as `2h30m`, `1h30`, `1.5h`, `1,5h`, `45 min` or
`2 hours`, or a bare number of hours. What cannot be read that way, such as `1:30`
or `1,000m`, is not counted, and the expanded card shows it under "Time not counted". A journal page is
the natural place for these. The day counted is the item's `[date: …]`, else
the date in its page's name. The expanded card adds them up for this week and the
last four weeks, both up to today, and in total.

## Focus

```markdown
${throughline.focus()}
```

Every open task in your space, in the order you would want to work through it:

| Section | What goes there |
| --- | --- |
| Overdue | the due date has passed |
| Doing | active tasks, unless overdue |
| Today | due today, or scheduled for today or earlier: ready to start |
| On hold | held tasks |
| Upcoming | dated within the next 7 days |
| Later | planned tasks with no date or a later one, folded |
| Backlog | backlog tasks with no near date, folded |

![The Focus list, in dark mode](docs/focus-dark.png)

A task goes in the first section that fits. Inside a section, active tasks come
first, then the earliest date. Click a row's icon to edit the task, with the
same panel as a projection's icon (a task on another kind of page gets a state
picker), and the row to open it. Focus uses SilverBullet's own list widget, so
its rows also work from the keyboard (see [KEYBOARD.md](KEYBOARD.md)) and have
a ⋯ menu. The browser remembers which sections you folded on each page. The list includes each task page's task, every task on other
pages, and dated subtasks on task pages. Pages under `Library/` are left out.

Type in "Find in Focus…" to see only the tasks with all your words in the title;
Escape clears it. It works together with the filters and is not remembered.

The bar above the list filters by project, state or category, date, tag, and
where the task lives (task pages, other pages, or a top-level folder). Your
browser remembers the filter for each page. Reset goes back to the starting
filter, which you can give the widget. A state, category or date Focus does not
know stays set, marked "(unknown)", and nothing matches it:

```markdown
${throughline.focus { project = "this" }}
${throughline.focus { category = "held" }}
${throughline.focus { when = "week", source = "Journal" }}
```

| Key | Values |
| --- | --- |
| `project` | a page name, `"this"` for the page the list is on, or `"none"` |
| `state` | a state, such as `"DOING"` |
| `category` | `"backlog"`, `"planned"`, `"active"` or `"held"` |
| `when` | `"overdue"`, `"today"`, `"week"`, `"month"` or `"undated"` |
| `tag` | a tag, without the `#` |
| `source` | a top-level folder, `"/"` for the top level, `"task-pages"` or `"other-pages"` |
| `id` | any text; two lists on one page need different ids to keep separate filters |

### The Focus panel

Throughline: Toggle Focus (`Ctrl+.` `m`) opens the same list in a sidebar, which
stays while you go from page to page. Opening a row shows the task in the page
beside it; on a phone, where the panel covers the page, it closes then. The
Filter button shows the filters. They, the folded sections and the find box are the
same on every page. The button in the panel's title bar moves it to the left or to
the top of the page. With the text cursor in the page and the panel open, the
shortcut goes to the panel; from the panel it closes it.

## Commands

| Command | What it does |
| --- | --- |
| `/task`, or Throughline: Make task page | Moves the task under the cursor and its subtasks to a new task page, leaves a projection in their place, and adds the projection to the project's list. `/task` works on any line: an empty one asks for the task's text and takes the suggested page name, and plain text becomes a task first. Otherwise the page name field starts empty; Enter takes the suggested name. It replaces SilverBullet's own `/task` |
| Throughline: New task (`Ctrl+.` `n`, or the pen button in the top bar) | From any page: asks for the task's text, then its project (the open project first when you are on one, then "No project", then the others), writes the task page and adds the projection to the project's list. You stay on the page you were on |
| Throughline: Undo (`Ctrl+.` `z`) | Undoes the last change that offered Undo, if it was made in the last 30 seconds, also after its notification is gone. `Ctrl+Z` stays the editor's own undo |
| Throughline: Open task (`Ctrl+.` `o`) | Opens the task linked from the cursor line (a projection, a `blockedBy`) with the cursor inside its state brackets |
| Throughline: Find task (`Ctrl+.` `f`) | Finds a task by its title or its project's name, among every task in the space, also closed ones, which come last. The tabs show all, open or closed tasks. Enter opens the task's page, or the page the task is on at its line |
| Throughline: Toggle Focus (`Ctrl+.` `m`) | Opens [the Focus panel](#the-focus-panel), or closes it when you are in it |
| `/due`, `/scheduled` | Writes `[due: <today>]` or `[scheduled: <today>]` at the end of the task's text (after its indented lines when it wraps) with the date selected, so typing replaces it. A date already there stays and is selected |
| `/repeat` | Writes `[repeat: weekly]` with the value selected; see [Recurring tasks](#recurring-tasks) |
| `/progress` | Writes `[progress: ]` with the cursor where the number goes |
| `/blocked` | Picks the blocking task by its title, among open tasks, and writes `[blockedBy: [[Tasks/…]]]` |
| Throughline: Filter Focus | Sets a Focus list's filters from the keyboard: a filter, then one of its values, until Escape |
| Throughline: Promote subtask | The same, for a subtask on a task page. The new page records `[partOf: [[Tasks/<parent>]]]`, so it still counts towards the parent's progress, as do its own subtasks. Remove that line and it no longer does. Ctrl+Z on the parent's page brings the subtask back there but keeps the new page: delete that one, or both count |
| Throughline: Delete task page | Deletes the task page and every projection of it, after showing you where they are. If the task has subtasks, the first window asks whether they become tasks of their own (in the same project) or are deleted too, and a second confirms that choice. Undo, in the notification that follows or with Throughline: Undo within 30 seconds, puts the projections back and keeps the page, which is only deleted after those 30 seconds. When subtasks are made tasks of their own the delete is immediate, and the confirmation says it cannot be undone. If the tab closes within the 30 seconds, the next time Throughline loads in that browser it offers Undo again for 30 seconds and then deletes the page, unless the page was edited or linked from a list again meanwhile: then it stays. The Delete buttons on board cards and in the task panel do exactly the same |
| Throughline: New project | Creates `Projects/<name>` with a board and the `## Tasks` and `## Updates` headings. It refuses names SilverBullet cannot store, such as one starting with `.` or ending in `.md`, and says why |
| Throughline: Create demo project | Creates four demo projects (Build Silverlineish, Launch party, Garden shed and User guide) with their task pages in `Tasks/Demo/`: every task state, dates, a blocker, progress, subtasks, a time entry, project statuses and updates of every health. It opens Build Silverlineish. Delete the four project pages and the folder to remove it. It writes nothing if any of its pages exists. The empty projects overview has a button for it |
| `/throughline-overview` | Inserts the projects overview and the Focus list, the two lines of a main page |
| Throughline: Post update | Asks how the project is going and for a line of text, then adds a dated update |
| Throughline: Set project status | Sets the open project's `status:`, or one you pick |
| Throughline: About | Shows the version you have loaded and offers to open the changelog. The version is also in the Throughline section of Configuration: Open |

In the `/` menu these are under "Throughline", and other names find them too:
`/todo` for `/task`, `/deadline` for `/due`, `/start` for `/scheduled`,
`/recurring` for `/repeat`, `/waiting-on` for `/blocked` and `/overview` for
`/throughline-overview`.

Delete task page is also on every board card and in a projection's editing
panel.

## Settings

Run Configuration: Open and find the Throughline section.

| Setting | Default | What it does |
| --- | --- | --- |
| Task folder | `Tasks/` | where task pages go; `Tasks` works too |
| Project folder | `Projects/` | where New project puts projects; `Projects` works too |
| Update cadence (days) | 7 | when an active project's health goes stale; twice this and it says Update missing |
| Upcoming (days) | 7 | how far ahead Focus's Upcoming section looks |
| Project icon | `folder-kanban` | the icon of project pages: any Lucide icon name |

There is no theme setting: the widgets take their background, text, lines and
accent from your SilverBullet theme, and follow it when you change it or
switch between light and dark. Only the status colours are Throughline's own.
The overview and a board in SilverBullet's dark theme:

<p>
<img src="docs/projects-dark.png" alt="The projects overview in the dark theme" width="49%">
<img src="docs/board-dark.png" alt="A board in the dark theme" width="49%">
</p>

The state and project status lists cannot be edited in the menu, which only
handles single values. To change them, copy the defaults into a `space-lua`
block on your `Library/Config` page and edit them there. That page was called
`CONFIG` before SilverBullet 3.0, and the server renames it on first start. A
`space-lua` block runs only from a page under `Library/`, so a copy on any
other page does nothing.

```lua
config.set("throughline.states", {
  { state = " ",         label = "Planned",   category = "planned",   column = "To do", drop = true },
  { state = "BACKLOG",   label = "Backlog",   category = "backlog",   column = "To do" },
  { state = "DOING",     label = "Doing",     category = "active" },
  { state = "WAITING",   label = "Waiting",   category = "held",      column = "On hold" },
  { state = "BLOCKED",   label = "Blocked",   category = "held",      column = "On hold", drop = true },
  { state = "x",         label = "Done",      category = "done" },
  { state = "CANCELLED", label = "Cancelled", category = "cancelled" },
})
config.set("throughline.projectStatuses", {
  { status = "active",  label = "Active",  category = "started" },
  { status = "planned", label = "Planned", category = "planned" },
  { status = "paused",  label = "Paused",  category = "paused" },
  { status = "idea",    label = "Idea",    category = "backlog" },
  { status = "done",    label = "Done",    category = "completed" },
  { status = "dropped", label = "Dropped", category = "canceled" },
})
```

States are listed in board order. Task categories are `backlog`, `planned`,
`active`, `held`, `done` and `cancelled`. Project categories are `backlog`,
`planned`, `started`, `paused`, `completed` and `canceled`, the same ones
Linear uses.

States with the same `column` share a board column. A card dragged into that
column takes the state marked `drop = true`, or the column's first. Done and
cancelled states always share the Done column. Only the default states have
icons; any other state shows as its name. An entry needs only its `state` or
`status`: without a `label` it shows by that name. A notification says when an
entry has no name, or a category that is not one of these. A task whose state is not listed
here stays on [the board](#the-board), in the first planned column.

## Working with an AI

SilverBullet has an MCP server, through which an AI such as Claude can read and
change your space. It is off by default. An administrator turns it on in the
Dashboard, under Settings, APIs: **Enable MCP**. Leave **Enable runtime API** on
too: without it the AI can only edit text, not call Throughline's functions or
see a board. The same page shows how to connect an AI.

The AI then finds the page `Library/tanekere/Throughline-Skill`, which tells it
how tasks and projects are written in your space and how to check its work. You
have nothing to set up, and it follows your own folders, states and statuses.

These functions ask nothing when they get their values, so an AI, or your own
Space Lua, can call them. They return the page's name, or `nil` and the reason
when nothing was written:

| Function | What it does |
| --- | --- |
| `throughline.newProject(name, status)` | Creates a project page and does not open it. `status` may be left out |
| `throughline.newTask(text, project, state)` | Creates a task page and lists it on the project. `text` may hold attributes, such as `[due: 2027-01-15]`; `project` and `state` may be left out. A second value with the name says the project could not be written, and what to add there |
| `throughline.postUpdate(project, health, text)` | Adds an update dated today. `health` is `on-track`, `at-risk` or `off-track` |
| `throughline.deleteTaskPage(page, subtasks)` | Deletes a task page and its projections at once, **without an Undo**. `subtasks` is `"keep"`, which makes them tasks of their own, or `"delete"` |

## Known limits

- Widgets are drawn when the page is. A state change made on another device,
  or by editing a task page by hand, reaches an open board within about three
  seconds; other changes made elsewhere show the next time you open the page.
- Projection icons are drawn in the editor only, not in the page picker or in
  completion.
- When you delete a task page, the server only learns of it at the next sync.
- Drag and drop needs a mouse. On touch screens, open a card and press a state,
  or change it from the task list.

## Development

`Throughline.md` is the whole library; `Throughline-Skill.md` tells an AI how to
use it, and has to stay true when the page formats or the functions it names
change. The library's code is also in `throughline.lua`,
an exact copy of the `space-lua` block for reading with syntax highlighting;
`python3 scripts/extract-lua.py` regenerates it after a change, and a release
fails if the two differ. Read the code from the top: a comment there maps the
sections and explains the two ideas most of the code follows.
[EXPLAINER.md](EXPLAINER.md) goes through every feature and links each part of
it to the lines that implement it.

`test-space/` is a small space with projects, task pages and journal entries
that exercise every feature. It holds no copy of the library: copy it into an
empty SilverBullet space together with this checkout's `Throughline.md`, as
`Library/tanekere/Throughline.md`, to try changes.
`test-overrides/` adds a custom state and folder settings.
`test-perf/Perf.md` times the main pieces on whatever space it is copied into.

### Tests

Unit tests for the helpers that work on page text, in plain Lua; see
[tests/README.md](tests/README.md):

```
python3 scripts/extract-lua.py
luajit tests/run.lua        # or lua5.4
```

`scripts/check.sh` runs these and every other check CI runs: the copy matches
`Throughline.md`, the version lines agree, the release has every page it needs,
`throughline.lua` parses. CI runs
it on every push to the GitHub mirror; Gitea runs no CI, so run it before
merging there.

A browser smoke test opens `test-space/` in a real SilverBullet and checks
that the projects overview, Focus, a board and a task page's bar render with
the expected counts and no Lua errors, and that a project card, a board card and
the task panel open. It needs Node and Playwright
(`npm i playwright && npx playwright install chromium`), and takes the
SilverBullet's URL:

```
node dev/smoke.mjs http://localhost:3000/ --load
```

`--load` first writes `test-space/` and this checkout's `Throughline.md`
(as `Library/tanekere/Throughline.md`) into that space over SilverBullet's
`/.fs/` API, so point it at an empty space. Leave it out when the space is
already loaded. The test changes the state of `Tasks/about-page` and puts it
back. `PLAYWRIGHT` (path to a playwright or playwright-core module)
and `CHROME` (a Chrome executable) override where they are found.

To release a version:

1. Set `tl.version` in `Throughline.md` to `X.Y.Z`, change the `Version` line
   above the code to match, and run `python3 scripts/extract-lua.py`.
2. Add a `## X.Y.Z (date)` section to [CHANGELOG.md](CHANGELOG.md).
3. Tag the commit `vX.Y.Z` and push the tag.

`python3 scripts/check-version.py vX.Y.Z` checks the first step; the release
fails if the tag and `tl.version` differ. After the release, set `tl.version`
to the next version with `-dev`, such as `0.3.1-dev`, change the `Version`
line to match and run `python3 scripts/extract-lua.py`, so a copy taken from
`main` does not claim to be the release. CI fails while the two differ.

The workflow in `.github/workflows/release.yml` then creates the GitHub release,
with `Throughline.md` and `Throughline-Skill.md` attached and the changelog
section as its notes. SilverBullet installs the pages in the `files:` list of
`Throughline.md` from the same release, and an install fails when one is
missing; `python3 scripts/check-files.py` checks that the list, the pages and
the workflow agree. A tag
with a suffix, such as `v0.0.4-rc1`, becomes a pre-release, which `ghr:`
installs skip.

## License

Throughline is licensed under either the [Apache License 2.0](LICENSE-APACHE)
or the [MIT license](LICENSE-MIT), at your option.
