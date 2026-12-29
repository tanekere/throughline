# Changelog

Throughline is alpha software. Versions were numbered 0.0.x up to 0.0.4;
0.1.0 follows. The first two were called 0.1 and 0.2 while they were being
written; they are 0.0.1 and 0.0.2 here and in the release tags, and are not
the same as 0.1.0.

Versions are released by pushing a tag `vX.Y.Z`; see Development in the README.

## Unreleased

- Faster in a space with many tasks: Throughline keeps what it read from the index and
  reads only the pages that changed. A change shows in the Focus panel sooner and
  without the pause while you type, project pages open faster, and so does
  Throughline: Find task. (#40)
- Fixed: a page that stops being a project, or becomes one, changes the chips in a
  Focus list on a page at once. (#40)
- Fixed (#76): with a library that makes SilverBullet's widget wrappers scroll,
  such as AdvancedPanelControl, a board on a project page was cut off on both
  sides on a wide screen, and the cards in To do could not be clicked.
- Fixed: of several tasks with the same text on a page, a state picked in Focus goes
  to the one you clicked, also when lines above it moved. When that cannot be told,
  nothing is written and Focus says so. (#40)
- Fixed: the tasks on a deleted page leave Focus at once. (#40)
- Fixed: on a task whose text goes on over indented lines, `/task`, `/due`,
  `/scheduled`, `/progress`, `/blocked`, the task panel and Delete task page
  keeping subtasks put the link or attribute at the end of the first line, in
  the middle of the sentence, and titles were cut there. The indented lines are
  now part of the task's text: it goes after the last of them (#75).
- Fixed: an impossible date such as `[due: 2026-13-45]` showed as another date
  (Feb 14) on cards and in the Focus list. It shows as written, underlined
  (#77).
- Fixed: Throughline: Post update with an empty text wrote a heading with
  nothing under it. It now says "Give the update some text" (#78).
- Fixed: Backspace, Enter or a letter pressed just after a state button moved a
  card went into the page. The button now keeps the focus while the card moves,
  and a key pressed while the board is drawn again is dropped. A card moved into
  a folded column leaves the focus on the line that unfolds it. (#74)
- Fixed: shortcuts such as `Ctrl+.` then `z` did nothing with the focus on a
  control inside a board card or a project card, or on a row of Focus. (#65)
- New: a task finished or cancelled from Throughline gets the date,
  `[completed: 2026-12-28]` or `[cancelled: 2026-12-28]`, and loses it when it is
  opened again. The Done column shows the last one first, with the date on the
  card, and a project card says how many tasks were done this week. A state typed
  by hand gets no date. Dragging a card into Done no longer adds it to the project
  page's list. (#17)
- New: recurring tasks. `[repeat: weekly]` (or daily, monthly, yearly, `3d`, `2w`)
  on a task opens it again when you finish it from Throughline, with its due and
  scheduled dates moved to the next time, and writes `[lastCompleted: ...]`. Set it
  with Repeat in the task panel or an open card, or with `/repeat`. (#24)
- New: Throughline: Find task (`Ctrl+.` `f`) finds any task by its title or project,
  open or closed, and opens it. Focus has a find box beside its title, which leaves
  the tasks with your words in the title. (#26)
- Throughline's commands have icons in the palette, and its slash commands a group
  of their own with icons and other names that find them: `/todo` for `/task`,
  `/deadline` for `/due`, `/start`, `/recurring`, `/waiting-on` and `/overview`. The
  pickers show the icon of a state or project status, the state a task has, and the
  project of a task. (#39)
- New: Throughline: Toggle Focus (`Ctrl+.` `m`) shows the Focus list in a panel
  beside whichever page is open. It can also sit on the left or at the top of the
  page. (#40)
- New: an AI that connects over SilverBullet's MCP server gets Throughline's
  rules. A second page, `Throughline-Skill.md`, is installed with the library;
  it says how tasks, projects and updates are written, which functions to call
  and how to check the result. If you save the library by hand, save both
  files. MCP is off by default in SilverBullet; the README says how to turn it
  on.
- New: `throughline.newProject`, `newTask`, `postUpdate` and `deleteTaskPage`
  ask nothing when they are given their values, and return the page's name, or
  `nil` and the reason. When `newTask` wrote the page but could not list it on
  the project, it returns the name and what is missing. Called over MCP without
  them, they and `pickProjectStatus` and `makeTaskPage` say so at once, where the
  call hung before. A change made over MCP is saved at once.
- Fixed: a board on a project page that is embedded in another page, or read
  rendered over MCP, shows that project's tasks. It showed those of the page
  that was open, often none. `throughline.focus { project = "this" }` does the
  same.
- Fixed: a key pressed in the task panel no longer changes the page behind it,
  where Tab indented the task's line and Enter split it. Tab stays in the
  panel, Enter and Space press its buttons. When it closes, the focus goes back
  to where it was, or to the editor if that is gone. SilverBullet's shortcuts
  still work. The panel no longer closes by itself when a board on the page is
  drawn again.
- Fixed: a date typed slowly in an open card was saved half typed, and the
  rest went into the wrong part of the date. A typed date is written when you
  leave the field or press Enter, as one change with one Undo, and the board
  waits with drawing itself again until then.
- Fixed: a deleted task page that no page lists stayed on the board and in
  Focus until it was gone for good. It disappears at once, and comes back on
  Undo or when the page is kept because it changed.
- Fixed: dragging the Progress slider in an open card dragged the card. An
  open card is dragged by its top part. Nothing else dropped on a board, such as
  text or a file, does anything.
- Fixed: after Ctrl+Z, a hand edit or a change from another device, the board,
  Focus and the links could show for 20 seconds, or until the next visit, what
  Throughline had written before.
- Fixed: a click on the last part of a projection's title opened the panel, not
  the page. A right click on its icon opened the panel too, and the next click
  did nothing.
- Fixed: one odd value no longer breaks or empties a view. A due date that was a
  number, `true` or a day like `2026-13-45` could replace the board with an
  error, and tags such as `[tags: [a, true]]` emptied Focus. A date or progress
  that cannot be read shows as written, underlined, with the reason as its
  tooltip, and is never overdue. The date and Progress fields of a card and the
  task panel say it too, and nothing changes on the page until you set a value.
- Fixed: a date with a time, `[due: 2026-12-25 14:00]`, or in quotes is filled in
  in the form, and counts as today or overdue on its day. `[progress: 60%]`
  counts as 60, and `[due: 2026-1-5]` is January 5 in every view.
- Fixed: promoting a subtask to a page of its own took it out of its parent's
  progress. A task page whose `partOf` links the parent now counts like a
  subtask on the parent's page, and so do its own subtasks: done as done,
  cancelled ones not at all. This also changes the percentage of tasks whose
  subtasks were promoted before.
- Changed: `due`, `scheduled` and `progress` of the tasks `throughline.sources`
  returns are an ISO date without its time, a number from 0 to 100, or `nil`. A
  value written in another way is in the task's `written`, under the same key.
- Fixed: a starting filter that Focus does not know, such as a state that is not
  in your settings, was dropped and every task showed. It stays set, marked
  "(unknown)". The overview says when no project has the status in its options,
  and a board when the page it is given does not exist.
- Fixed: a state without a `label` broke the board and the overview. It shows by
  its name. An entry without a name, or with a category that does not exist, is
  said in a notification, and the rest of the list is used. A setting of the
  wrong type, such as `"soon"` for the update cadence, counts as not set; when it
  is one of the lists, one state or status is left, and a notification says so.
- Changed: column titles and the labels of states and statuses are plain text;
  Markdown in them shows as written.
- Fixed: a card's title and the task panel's are drawn as in Focus. Before,
  `${...}` was run, HTML was applied, and `1.`, `#`, `>` or `-` at its start made
  a list, heading or quote.
- Fixed: an update with another attribute before its health, such as
  `### 2026-12-20 [by: Ann] [health: at-risk]`, showed the text of another
  update, or "No text.".
- Fixed: a task's progress counted the subtasks of other lists on its page.
  Only those nested under the page's own task count, so the percentage of some
  tasks changes.
- Fixed: a card dropped among cards that the project page does not list jumped
  above them. The ones above it are added to the list with it, each after the
  card above it, also when the page has several lists. In the Done column only
  the dropped card is added, so there it still goes above them. Cards that are
  not listed and have the same or no due date are in the order of their names.
- Fixed: dragging a card whose task is named in an update moved the update's
  line. Nothing is moved from or added to an update, and a link there no longer
  gives a card its place. A `# comment` in a code block or a `#tag` at the start of
  a line no longer ends an update.
- Changed: a list item that links to a task and says more, such as
  `- [[Tasks/x]] waits for Bob`, is a note, which dragging a card neither moves nor
  adds to. Only under a `## Tasks` heading does it still list the task. A task that
  has no other line on the project page now shows after the listed ones and counts
  as "not in the list": press Add, or put your list under `## Tasks`. A line under
  `## Tasks` gives a card its place before one elsewhere.
- Fixed: a task added after a group in a numbered list could turn the next group
  into text, and so could moving the first item of a numbered list right under
  text. The item that comes first there gets the number 1.
- Fixed: Undo after a drag to another column on the project's own page put the
  state back but left the lines added to the list.
- Fixed: a card moved between a bullet list and a numbered list could become part
  of the text above it. Its line takes the kind of marker of its neighbour, also
  when it is added to the end of a list.
- Fixed: a title with `]]` in it, or `]` at its end, broke the line that lists the
  task. Such brackets get a space between them. Deleting a task with a bracket
  in its title removes its lines too; before, they stayed and the page was kept.
- Fixed: "not in the list" counted tasks that are done by a `done:` attribute, and
  for a moment those just deleted.
- Fixed: `[time: 1h30]` counted as one hour and `[time: 1,5h]` as five. They are 90
  minutes. A time that cannot be read whole, such as `1:30` or `about 2h`, is not
  counted, and the project's expanded card shows it. Days to come no longer count
  for this week and the last four weeks.
- Fixed: `${throughline.projects { status = "done" }}` showed no project until you
  pressed Show completed. Done and Dropped show from the start when `status` names
  them.
- Fixed: a task that is only a link had no title. It shows the name of the linked
  page or, for a link to its project, of its own page.
- Changed: a link without an alias stays in a title, by the last part of its name:
  `Call [[People/Bob]] about invoice` shows as "Call Bob about invoice", where it was
  "Call about invoice". A link to a project without an alias is still left out, and
  so is an embed such as `![[shot.png]]`, which left a "!". List lines written before
  keep their text.
- Fixed: the overview counted a task that is done by a `done:` attribute as To do.
  Such a subtask did not count as done in its parent's progress; a task blocked by
  such a task still looked blocked, and its link's due date was red.
- Fixed: a task that links to a heading or a place in its project,
  `[[Projects/Website#Goals]]`, was not on the project's board, and Make task page and
  New task did not list it. A project named only in a `project:` attribute,
  `[project: [[Projects/Website]]]`, gets a link on the new task's line as well.
- Fixed: a link to a project in another attribute, such as `blockedBy`, could decide
  the project of a task that gets a page of its own. The order is: a link in its text,
  its `project:` attribute, the task it is nested under, the page it is on. Links in
  code and in comments do not count, nor, on a task page, those of its other tasks.
- Fixed: Delete task page, keeping the subtasks, lost a line at the margin that goes on
  a subtask's text, and all subtasks after it. They are kept now, and so are subtasks
  that stand deeper than a heading, quote or text above them. The confirmation says
  which subtasks go to a project of their own.
- Fixed: a table right under a task became text when the task got a page of its own.
  A blank line is put after the link where what follows needs one.
- Fixed: a board that is scrolled sideways, as on a phone, jumped back to its first
  column after every change.
- Fixed: after `Ctrl+.` `z` and other commands in the task panel, and right after a
  card's Delete or a change that Focus' filter hides, keys could change the page.
- Fixed: the Progress slider changed its length while it was dragged, so the value
  ended elsewhere than aimed. Dragged back to where it was, it said a value that is
  not on the page.
- Fixed: a wide gap between the icon of a state such as `[DOING]` and the text.
- Fixed: a task on two boards of one page opened on both; a notification could name
  the page of a task just written, not the task; a project with only cancelled
  tasks said "No tasks"; and a blank state that is not in the settings had an empty
  label.
- Changed: a mistake in the settings is said again when it is made again, and not
  when another entry is inserted above it.
- Changed: one look instead of two themes. Cards, panels and shadows are
  lineish's; backgrounds, text, lines and the accent come from your
  SilverBullet theme, and follow it and light/dark without a reload. Status
  colours stay Throughline's own, and small text is easier to read (#57).
- Removed: the Theme setting, `throughline.theme`. A `config.set` for it left
  in `Library/Config` does nothing and can be deleted (#57).
- Changed: Focus uses SilverBullet's own list widget. It looks the same and
  is faster on a large space. New: the whole row opens the task, rows work
  from the keyboard, each has a ⋯ menu, and folded sections stay folded over
  a reload, per page and browser. The icon and the title are no longer
  separate Tab stops. A starting filter that no task matches now stays set and
  shows an empty list; before, it was dropped without a word. Titles keep
  their Markdown, on one line: a title starting with `#`, `>` or `-` no
  longer becomes a heading, quote or list. HTML tags and `${...}` in a title
  show as written, and an image shows as its description. A link in a title
  opens in a new tab without also opening the task (#40).
- Fixed: on SilverBullet 3 the board was held inside the text column, so an
  open card's form was unreadable. The board is as wide as the editor again,
  up to 1200 px, and in a narrow card each field goes under its label (#40).
- Fixed: a project name with Markdown characters, such as `*`, shows as
  written in the overview, where it was formatted before (#40).
- Fixed: a board could fail its first draw after a cold start with "attempt
  to get length of a nil value" and then draw itself again (#60).
- Fixed: short vertical bars before and after the board and the overview
  (#68).
- Fixed: the board and the overview no longer have an extra blank line above
  and below, and do not move when a card is opened. While a page loads they
  and Focus keep their place, without a bar or an empty box. SilverBullet's
  three-dot handle is to the left of the board. The keyboard's focus ring in
  Focus is whole again.
- Fixed: a new project, and three of the demo's, opened with the source of the
  board instead of the board. For a project you already have, add an empty line
  above `${throughline.board()}`.
- Fixed: the board of a project page embedded in another page was cut off on
  both sides. It is as wide as the embed now.
- Fixed: in a short window, or low on a phone's screen, the task panel covered
  the task it belongs to. It goes beside it or to the top, or scrolls.
- Fixed: on a phone the state icon in Focus is level with the first line of a
  long title, and the overview's two buttons wrap together. Focus is as wide as
  the overview, and cards without dates or tasks have no empty space at the
  bottom.
- Fixed: in the dark theme the Progress slider had a bright white track. A
  board's and the task panel's scroll bars follow the theme too.
- Fixed: small text, such as the overdue and today chips, stays readable in a
  theme with a coloured background (at least 4.5:1 in the themes tested). The
  grey icons and the arrow of Focus's filters take their grey from the theme.
- Fixed: the focus ring of a board's "not in the list" button is whole.
- New: a Project icon setting, `folder-kanban` by default, for the icon of
  project pages (#68).
- Faster: a project card in the overview builds its expanded half (latest
  update and figures) when it is first opened, as board cards do; cards
  drawn open still build it at once. On a large test space (46 projects)
  `throughline.projects()` went from about 320 to 120 ms warm (#61).
- Changed: the cache of task states is also dropped once it is more than
  60 seconds old, when it is next read, so a missed index event heals
  within a minute (#62).
- Changed: Throughline: Create demo project makes four projects, Build
  Silverlineish, Launch party, Garden shed and User guide, whose tasks in
  `Tasks/Demo/` use every state, dates, a blocker, progress, subtasks, time,
  and every project status and health. It still writes nothing if any of
  its pages exists (#63).
- New: a New task button in the top bar runs Throughline: New task. Its
  project picker lists the open project first when you are on one, then
  No project, then the others (#64).
- Changed: notifications name what changed, short and in the past tense:
  `"Write the brief" moved to Doing`, `Due date of "Write the brief" set
  to Dec 20`, `"Write the brief" deleted`. New: Throughline: Undo
  (`Ctrl+.` `z`) undoes the last change that offered Undo for 30 seconds,
  also after the notification is gone. A deleted task page is now deleted
  after those 30 seconds (#65).
- Changed: deleting a task page whose subtasks become tasks of their own
  says "This cannot be undone" in the confirmation. A delete interrupted
  by closing the tab within its 30 seconds is remembered in the browser:
  the next load offers Undo again for 30 seconds, then deletes the page.
  A page edited since, or listed again, is kept instead (#66).
- New: `scripts/check.sh` runs every check (the copy matches the page, the
  version lines agree, Lua syntax, unit tests) and CI runs it on every push
  and pull request on the GitHub mirror. It also reports EXPLAINER.md line
  links that no longer point at what they name, without failing yet (#12).
- Fixed: the unit tests pass again: the test fake answers the mention query
  the task delete uses, and the tests follow the current overdue rule and
  the delete that waits for Undo (#54).
- New: a change made from a widget to another page than the one you are on
  says what it did, with an Undo button for eight seconds: "Moved to Doing",
  "Due date cleared", "Website: Paused", "Deleted Tasks/x". Undo writes the
  old value back, only if nothing changed it since; after a drag it also
  puts the card back in its place in the list. A deleted task page is only
  deleted once the notification is gone, so Undo keeps it and puts its
  projections back. A write that fails is outlined in red on the control
  that made it, with the reason as its tooltip, and a card or field goes
  back to what it showed (#22).
- Changed: a Focus row's icon opens the task panel for a task page's task,
  the same panel as a projection's, so dates, blocker and progress can be
  edited from Focus; other tasks keep the state picker. Opened with Enter, the
  panel's current state gets focus and Escape returns to the row. The panel
  is measured before it is placed, instead of assuming its size (#21).
- Changed: task states are written with SilverBullet's `object.update`,
  which checks the task is still where it was read and is one undoable edit
  on the open page, and new task pages and projects with
  `object.createPage`, which refuses a name taken meanwhile instead of
  writing over that page. Dates, blockers, progress and project status keep
  Throughline's own writes: `object.update` quotes dates, breaks link
  values, collapses double spaces in the task text and adds a second
  frontmatter block to an empty one (#38).
- Checked: on SilverBullet 3 the Focus list, the boards and the projects
  overview redraw themselves after any change, Throughline's own included,
  keeping open cards, folded sections, the filter and the scroll position;
  nothing more was needed (#20).
- Fixed: New task (the board button and the command) accepted text that is
  only a link, such as `[[Notes/x]]`, and wrote `- [[Tasks/task|]]`. It now
  says "Give the task some text first", as Make task page does (#18).
- New: Throughline: New task (`Ctrl+.` `n`) creates a task from any page. It
  asks for the text and the project, "No project" first, writes the task page
  and adds the projection to the project's list, and leaves you where you
  were (#18).
- New: Throughline: Create demo project writes a small project in
  `Projects/Throughline demo` with task pages in `Tasks/Throughline demo/`,
  and the empty projects overview has a button for it. It writes nothing if
  any of those pages exists. `/throughline-overview` inserts the overview and
  the Focus list on the current page (#23).
- Fixed: `/task` on an empty line asked for the text and then for the page
  name, and an Enter pressed between the two prompts went into the page and
  left an empty `- [ ] ` line. It now takes the suggested page name without
  asking; Make task page and `/task` on a line with text still ask (#43).
- Fixed: New project let through names SilverBullet cannot store and showed
  its raw "Couldn't write file" error. It now refuses names containing `#`,
  `@`, `$`, `<` or `>`, names starting with `.` and names ending in an
  extension such as `.md`, and says why. Repeated slashes in a folder setting
  are collapsed, and `/` means the default (#45).
- Faster: the background tick no longer rebuilds the task state cache every
  third second. SilverBullet's `page:indexed` event clears it when a task page
  changes, links outside the task folder no longer ask for it, the tick does
  nothing in a hidden tab, and it no longer moves board cards and Focus rows,
  which SilverBullet 3 redraws by itself. On a test space with 600 notes,
  46 projects and 310 task pages, the slowest tick went from 22 to 60 ms,
  every third second, to under 3 ms (#9).
- Faster: the project list asks the index for pages tagged `project` instead
  of loading every page, the overview no longer loads every page a second time
  for last-activity dates, and it sorts tasks and logged time by project in
  one pass instead of one pass per project (#10).
- Faster: the projects overview takes update dates and health from the
  index, and reads a project page only for the text of its latest update,
  when the card opens. With #10, building the overview's data for 46
  projects went from 280 to 490 ms to about 40 ms (#11).
- Fixed: the projects overview's count included projects its `status`
  option leaves out, and `showCompleted = true` overrode a Hide completed
  choice at the next redraw. The count now matches the cards, and the choice
  you made on the page wins (#48).
- Project pages are marked through `tag.define` on the `project` tag instead
  of a check every second: they get an icon (`folder-kanban`) and a class
  that hides SilverBullet's Linked Tasks and Linked Mentions panels (#37).
- Documented the `status` and `showCompleted` options of
  `throughline.projects()` and a board for another project,
  `throughline.board("Projects/Name")`, in the README (#19).
- Fixed: `/task` and Throughline: Make task page wrote at offsets taken
  before their prompt, so an edit from another client while the prompt was
  open (Hermes, another tab) made them overwrite other text. They now find
  the task line again by its content after the prompt, and write nothing if
  it is gone, changed or appears twice (#42).
- Fixed: on SilverBullet 3, a write rebuilt the board, the projects overview
  and the Focus list, closing the open card, project card, Done column or
  Focus section and dropping keyboard focus. They are now drawn as the user
  left them, and the pressed button or edited field gets focus back (#36).
- Changed: only a passed due date makes a task overdue. A task whose
  scheduled date is today or has passed goes to Today in the Focus list, or
  stays in Doing when it is active; its scheduled chip is no longer red, and
  the `when = "overdue"` filter no longer matches it (#16).
- Fixed: a linked list item such as `- [[Projects/Website]] context` or
  `- [text](url)` was treated as a task by `taskLineIn`, `subtaskBlocks`,
  `blockAt`, `tl.setTaskStateAt`, `/task` and `taskLineAtCursor`, corrupting
  the line when changing the task's state or attributes or running task
  commands (#2).
- Fixed: a task page, column, project status or filter whose name contains
  `"` or `\` made a widget lookup throw "not a valid selector", so changing
  that card's state, dragging it or redrawing its chips did nothing (#8).
- Fixed: setting a project status added a second frontmatter block when the
  page's frontmatter was empty, ended the file without a newline after the
  closing `---`, or used CRLF line ends. A `status:` written as an indented
  list is now replaced whole (#6).
- Fixed: deleting a task page also removed the blank lines above each of its
  projections (#5).
- Fixed: with two boards on one page, dragging a card on the second board
  put the drop line and the card on the first board and reordered the project
  page with the wrong neighbours; a card dropped on another project's board
  was added to that project's task list. A task shown on two boards now
  updates on both after a state or date change (#3).
- Fixed: a Task folder or Project folder setting without a trailing slash
  made New project create `ProjectsWebsite` and matched unrelated folders
  such as `ProjectsOld/`. The folders are now trimmed and get the slash
  added. New project refuses an empty name and names containing `/`, `|`,
  `[` or `]` (#7).
- Fixed: deleting a task page deleted the page before making its subtasks
  tasks of their own, so a failed write lost them. It now makes the subtasks
  tasks first, then removes the projections, and deletes the page last; if a
  step fails it stops, keeps the page, and says what was already done (#4).
- Requires SilverBullet 3.0.1. The Edit task bar is a page-top view instead
  of a `hooks:renderTopWidgets` listener, so it appears once the index has the
  task: on a fresh client it was missing on most loads. Deleting a task page
  finds projections through `index.relations("mention")`, and the dark
  colours key off `data-sb-scheme`; `index.links` and `data-theme` are
  deprecated in 3.0. The README describes installing, updating and settings on
  3.0 (`Workbench: Libraries`, `Library/Config`) (#35).
- Tests: unit tests in plain Lua for the helpers that read and rewrite page
  text (`luajit tests/run.lua`), and a browser smoke test that checks the
  widgets render in a real SilverBullet (`node dev/smoke.mjs <url>`). The
  library's local helpers are listed on `throughline._test` for them (#13).
- The library knows its version: `tl.version`, shown in the Throughline
  section of Configuration: Open, on the library page and by the new
  Throughline: About command, which also opens the changelog. A release tag
  that does not match it fails (#15).

## 0.2.0 (2026-11-17)

Design pass: one look for both themes, and a board that works without a mouse.

- The native theme, the default, has the same cards, panels and solid
  hairlines as lineish, in the colours of your SilverBullet theme, light or
  dark. Widgets use the interface font; the dotted outlines are gone.
- Chips are quiet words with an icon: a flag for due, a calendar for
  scheduled, a barred circle for blocked by. Only overdue and today are
  tinted. The ⚑, ▸ and ⛔ characters are no longer used in the widgets.
- Board cards no longer repeat the project's name.
- An open board card starts with the state buttons, so a state can be changed
  without dragging: on a touch screen, or from the keyboard.
- The task panel's states are an even grid, its fields line up, and the clear
  buttons sit in a column of their own.
- Focus: the filters are pills; Reset shows only while a filter is set. A
  row's icon and title can be reached with Tab and pressed with Enter or
  Space, and the icon's click area is larger.
- Phones: the board scrolls one column at a time, Focus rows put the title
  above its details, the filters scroll on one line, and the task panel opens
  as a sheet at the bottom of the screen. Buttons are larger for fingers.
- Empty states: a board column with no cards says "No tasks", and the
  overview and the Focus list say how to start when there is nothing yet.
- Keyboard focus shows a ring on every control; animations respect the
  reduce-motion setting.

## 0.1.0 (2026-10-22)

- Long text never spills out of a card, row, column, panel or chip. Collapsed
  views shorten it with "…" (hover for the full text); expanded cards, project
  cards and the task panel wrap it, so it is all visible there.
- Card buttons and toolbars wrap onto a second line on narrow screens.
- README: full installation, updating, manual install and removal steps.
- The library page explains how overview, projects and tasks fit together,
  and has a quick tutorial.
- An open card shows the task's dates, blocker and progress, and a View full
  task button; the notes and subtasks stay on the task page. A closed card's
  title shows at most two lines; an open card shows it in full.
- The blocking task's name is a link to it in an open card and the task panel,
  at most three lines long.
- Deleting a task with subtasks, from a board card, the task panel or the
  command alike, first asks whether its subtasks become tasks of their own
  (same project, listed on its page) or are deleted too, then asks you to
  confirm that choice. Without subtasks there is one confirmation.
- A task page's first line is plain text again: on the line with the cursor
  the state shows as `[BLOCKED]`, ready to edit. A click on a state places the
  cursor instead of cycling it, and SilverBullet's ▾ state menu is gone.
- An **Edit task** button above every task page opens the task's editing
  panel.
- A linked task on a task page's first line, such as its `blockedBy`, opens
  the editing panel from its icon or date, as a projection does. Long links
  that wrap work too.
- Keyboard: `/task` works on any line, `/due`, `/scheduled`, `/progress` and
  `/blocked` write attributes, Throughline: Open task (`Ctrl+.` `o`) opens the
  linked task with the cursor in its state, and Throughline: Filter Focus sets
  the Focus filters from the palette. See KEYBOARD.md.
- The task page name field starts empty: Enter takes the suggested name.
- The delete window wraps its warning about projections, and its Ok is red.

## 0.0.4 (2026-10-21)

- If your space has an older copy of Throughline under a different page name
  in `Library/`, remove it after installing this one, so only one copy loads.
- The test spaces use neutral example data.
- `throughline.lua`: the library's code on its own, for reading with syntax
  highlighting. EXPLAINER.md links into it.
- Fixed: reordering cards, posting an update or adding a projection to a
  project page dropped the page's last line when its text did not end with a
  newline.
- Board cards mark a date that is today in amber and say "Today", as the
  Focus list already did.
- Click a projection's icon, or its due date, to edit the task in place: a
  panel with its state, due and scheduled dates (with the browser's calendar)
  and progress. It replaces the state picker. Every change writes at once.
- Blocked by: choose the task that blocks this one from the panel or a card,
  or clear it. Stored as `[blockedBy: [[Tasks/…]]]`; board cards and Focus
  rows show "⛔ blocked by …", struck through once the blocker is finished.
- Projections show the task's due date after the link, red once past.
- Progress: a task's `[progress: n]`, else its share of done subtasks. Shown
  as a ring on the board card.
- An expanded board card has the same date and progress fields; its body is
  built when it is first opened, so boards draw faster.
- The board card's state dropdown is gone; change state by dragging, or from
  the task list.
- A state changed anywhere on the page (the task list, a Focus row) moves the
  board card at once, and icons no longer flip back to the old state for a
  few seconds after a change.
- Faster: projection icons appear about 0.1 s after a page opens instead of up
  to 1 s; the Focus list draws in about half the time on large spaces; a
  filtered Focus list no longer shows unfiltered first.
- Board: a New task button at the end of the To do column creates a task page
  for the project and adds its card at once.
- Board: Hide backlog, in the To do column's header of every board, hides
  backlog cards on all boards; the browser remembers the choice.
- The thin border SilverBullet draws round a widget no longer shows above and
  below the board, the projects overview and the Focus list.
- The Focus list's total in its header follows the filter, like the section
  counts.
- EXPLAINER.md: every feature, the code behind it, with screenshots.
- The code is reorganised and commented for reading; no other behaviour
  changed. The README is rewritten for people new to Throughline, with
  screenshots.

## 0.0.3 (2026-10-20)

Themes, settings in the Configuration menu, releases.

- Installs and updates come from the latest full GitHub release:
  `share.uri` is `ghr:tanekere/throughline/Throughline.md`.
- Theme setting in the Configuration menu (Throughline → Theme): `native`
  (default) or `lineish`.
- native: SilverBullet's own font, colours and buttons; no panel backgrounds or
  shadows; dotted rules and outlines; chips as plain words; the projects
  overview stays in the text column. Light and dark.
- lineish: the 0.0.2 look, unchanged.
- The done and completed icons and the progress ring now take the theme's
  colours instead of fixed ones.

## 0.0.2 (2026-10-19)

Projects, health and a Focus list, after Linear.

- State categories: backlog, planned, active, held, done, cancelled. The
  library acts on the category; every default state has one. 0.0.1
  configurations without categories still work.
- New state `[BACKLOG]` (dashed circle), sharing the To do column with `[ ]`,
  now labelled Planned. A card dropped into To do becomes `[ ]`.
- Project status from frontmatter `status:`: Active, Planned, Paused, Idea,
  Done, Dropped by default (`throughline.projectStatuses`), with categories.
- Project updates: `### <date> [health: on-track|at-risk|off-track]` under
  `## Updates`. Health shows stale after `throughline.updateDays`, and
  "Update missing" after twice that.
- `throughline.projects()`: project cards in sections by status, completed
  hidden behind a toggle. Health, progress ring, per-column counts. Expands
  into a stats sheet with the latest update, status selector, progress,
  overdue and upcoming counts, next due, time logged and last activity.
- Time logging: `[time: 2h30m]` on any item or task linking a project.
- `throughline.focus()`: Overdue, Doing, Today, On hold, Upcoming, Later,
  Backlog. Change state from the row; filter by project, state or category,
  date, tag and source; the browser remembers the filter per page.
- Commands: `Throughline: New project`, `Throughline: Post update`,
  `Throughline: Set project status`.
- Board column headers carry their state icon. New look throughout: Inter
  where installed, hairline borders, Linear's status shapes and colours.

## 0.0.1 (2026-10-18)

First version.

- Task states with icons: DOING, WAITING, BLOCKED, CANCELLED.
- Task pages as the source of a task; projections as links with live state.
- `throughline.board()`: Kanban with folded Done column, inline card
  expansion, drag to change state and to reorder, state dropdown for touch.
- Card order taken from, and written back to, the project page's task list.
- Commands: make task page, promote subtask, delete task page; `/task`.
- Configuration: task folder, project folder, states.
