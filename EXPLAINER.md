# How Throughline works

This document walks through every feature of Throughline and points at the code
that implements it. Each section starts with what you see, explains the flow
from your action to the change in your pages, and ends with a table of the
pieces and links to their lines.

The whole library is one file, [`Throughline.md`](Throughline.md): a
`space-lua` block for the behaviour and a `space-style` block for the look.
Links to the behaviour point to [`throughline.lua`](throughline.lua), an exact
copy of that block that GitHub shows with syntax highlighting; links to the
look point to the stylesheet in `Throughline.md`. The [README](README.md)
covers installing and using it. Line links are correct for the version this
file was written with; if they drift, search for the function name.

## Contents

- [How it fits together](#how-it-fits-together)
- [Quick tutorial](#quick-tutorial)
- [Task states and their icons](#task-states-and-their-icons)
- [Task pages](#task-pages)
- [Projections](#projections)
- [Making, promoting and deleting task pages](#making-promoting-and-deleting-task-pages)
- [The board](#the-board)
- [Project status, updates and health](#project-status-updates-and-health)
- [Time logging](#time-logging)
- [The projects overview](#the-projects-overview)
- [Project commands](#project-commands)
- [The Focus list](#the-focus-list)
- [Focus filters](#focus-filters)
- [The keyboard](#the-keyboard)
- [Settings and colours](#settings-and-colours)
- [Shared machinery](#shared-machinery)

## How it fits together

Throughline organises work in three levels, each one page deeper than the
last:

1. **Overview.** One page, usually your index, holds the projects overview and
   the Focus list. It is where you start the day: every project as a card, and
   every open task in the order to work through it.
2. **Projects.** Each project is a page tagged `#project`. It holds the
   project's board, its task list under `## Tasks`, and dated updates under
   `## Updates` that set its health.
3. **Tasks.** Each task that needs room has a task page in `Tasks/`. Its first
   task line is the task: state, dates, blocker, progress. The rest of the page
   is its notes and subtasks.

A task appears on the levels above it as a link, a projection, with its live
state. Change it at any level and the task page is what changes, so every view
agrees.

## Quick tutorial

The tutorial lives on the library page itself, so it is in your space once
Throughline is installed: open `Library/tanekere/Throughline`, or read it in
[`Throughline.md`](Throughline.md#quick-tutorial). In short: put the projects
overview and the Focus list on your main page, press New project there, then
New task on the project's board, and click a task's icon in the project's task
list to set its dates, blocker and progress.

## Task states and their icons

Every task has a state, such as `[DOING]` or `[x]`. Each state has a label, a category and, for the default states, an icon. The icon appears in the editor, on the board and Focus widgets, and on links to task pages.

![Task states in the editor](docs/explainer/states-editor.png)

### How it works

The states are a setting, `throughline.states`. Its default holds seven states in board order. `tl.states` reads the setting through `tl.listSetting`, which gives every entry a label and leaves out one without a name, saying so once in a notification. It reads the setting anew at every call, because `config.insert` changes the list in place. The loop after it registers each custom state with SilverBullet's task-state system, so completion and the state picker know the name. The loop skips the `" "` and `"x"` states, which are the standard markdown checkboxes. It marks a state as done when its category is `done` or `cancelled`.

Other code asks `tl.categoryOf` what a state means. `tl.categoryOf` looks the state up with `stateEntry` and returns its `category`. A setting without categories still works. In that case `tl.categoryOf` reads `closed = true` as done, and it takes the category from `defaultCategories` for the default state names. Any other name counts as planned.

Three functions build on the category and the label:

- `tl.isClosedState` is true for the `done` and `cancelled` categories.
- `tl.labelOf` returns the state's `label`, or its name when it has none.
- `tl.columnOf` returns `closed` for a closed state. Otherwise it returns the state's `column`, or its label. The board groups cards by this value.

When a card is dropped into a column, `tl.columnState` picks the state. A closed column gives `x`. Any other column gives the state marked `drop = true`, or else the column's first state.

Everything stays plain text. With the cursor at the line's list marker, which SilverBullet marks with `.sb-li-cursor` (in a numbered list always), the stylesheet drops the icon and shows the state as its text again, brackets and all, so it can be selected and typed over like any word. SilverBullet's own state menu, the ▾ after a state, is hidden. SilverBullet also cycles a state on a click; [`tl.onLinkClick`](throughline.lua#L5972) stops that click in the capture phase, before the editor sees it, so a click only places the cursor (which happened on the press). Checkboxes, `[ ]` and `[x]`, still toggle on a click. To change a state you type it: inside the brackets SilverBullet's completion lists every state.

`shownState` turns a state into the name the stylesheet uses in `data-tl-state` attributes. It maps `" "` to `todo` and `x` or `X` to `done`. The State icons block in the stylesheet draws the icon in three places: SilverBullet's own task marks, the widgets, and projection links. Each default state has its own rule. A custom state has no icon. A projection shows its name as a small label, and a widget shows a plain ring.

| Piece | Code |
| --- | --- |
| The states setting | [`throughline.states`](throughline.lua#L84) |
| Reading the setting | [`tl.states`](throughline.lua#L221) |
| Registering custom states with SilverBullet | [`taskState.define`](throughline.lua#L237) |
| Finding a state entry | [`stateEntry`](throughline.lua#L582) |
| Fallback categories for default names | [`defaultCategories`](throughline.lua#L588) |
| The category of a state | [`tl.categoryOf`](throughline.lua#L605) |
| Closed or not | [`tl.isClosedState`](throughline.lua#L617) |
| The label of a state | [`tl.labelOf`](throughline.lua#L622) |
| The board column of a state | [`tl.columnOf`](throughline.lua#L649) |
| The state a dropped card takes | [`tl.columnState`](throughline.lua#L658) |
| The name used in `data-tl-state` | [`shownState`](throughline.lua#L684) |
| Icons for the states, in the stylesheet | [`State icons`](Throughline.md?plain=1#L7173) |
| The state as text on the cursor line, no ▾ menu | [`Everything is plain text`](Throughline.md?plain=1#L7353) |
| A click on a state places the cursor | [`tl.onLinkClick`](throughline.lua#L5972) |

## Task pages

A task page is a page in the task folder, `Tasks/` by default. Its first top-level task is the task, and the rest of the page is its notes. Every projection of the page shows that task's state. Changing the state from a projection writes to the task page.

### How it works

`tl.sources` walks the task index for top-level tasks on pages in the task folder. It keeps the earliest task on each page, which is the page's source. Given a project name, it keeps only the sources that link to that project. The result has one task per task page.

`tl.setTaskPageState` changes the state of one page. It reads the page with `tl.read` and finds the first task line that starts at the left margin. It writes the new state with SilverBullet's `object.update`, passing the task's position and its current state: SilverBullet parses the page again and refuses ("object moved") unless a task in that state still starts there, so a stale position never changes another line; `attempt` then reads the page once more and tries again. On the open page the change is one undoable edit. Then it records the new state with `tl.noteState`, so every icon shows it at once (see Projections). It returns the state the task had, which an Undo writes back, or nil and the reason when it wrote nothing (no task on the page, a failed write). When the task is closed or opened again, `tl.stateEdit` works out its text with the `completed` or `cancelled` date as well, and state and date are written in one go; an open task with a `repeat` that is finished gets `tl.repeatEdit` instead, which opens it again with its next dates (`tl.nextDate`) and its finished subtasks open; that edit is the second result, and an Undo hands it back as the fourth argument to restore the text exactly. With a third argument it writes only while the task is still in that state, which is how an Undo avoids overwriting a later change.

[`tl.setTaskAttr`](throughline.lua#L1859) sets one attribute, such as `[due: 2026-11-01]`, on the same task line: it replaces the value when the attribute is there, appends it at the end of the task's text when not ([`tl.textEnd`](throughline.lua): the task line, or the last indented line a wrapped one goes on over), and removes it when the value is empty. It returns the old value the same way, for an Undo. It splices the text itself rather than use `object.update`, which writes a date as `[due: "2026-11-01"]`, turns a link value into an escaped string, and collapses double spaces in the rest of the line. [`tl.taskAttrs`](throughline.lua#L1797) reads the attributes back from the line. Both find the line with [`taskLineIn`](throughline.lua#L1628), which `tl.setTaskPageState` uses too.

Above every task page sits an **Edit task** button. A page-top view, [`throughline.taskbar`](throughline.lua#L6101), shows it, only for pages in the task folder that have a task. SilverBullet runs the view when a page opens, and again when the index query in it changes, so on a fresh client the button appears once the index has the task. It opens the same panel as a projection's icon (see Projections), for the page's own task, so the first line can stay plain text while the mouse still has a form.

`tl.read` and `tl.write` choose the route for a page. For the page open in the editor, they read and set the editor's text. Other pages go through `space.readPage` and `space.writePage`. The code comment says that writing the open page behind the editor leaves a stale buffer, and that a later save writes over the change. For the open page, `tl.write` also skips the write when the text is already the same.

| Piece | Code |
| --- | --- |
| Finding the source task of each task page | [`tl.sources`](throughline.lua#L1394) |
| Changing the state of a task page | [`tl.setTaskPageState`](throughline.lua#L1832) |
| Finding the task line on a task page | [`taskLineIn`](throughline.lua#L1628) |
| Setting or removing one attribute | [`tl.setTaskAttr`](throughline.lua#L1859) |
| Reading the attributes | [`tl.taskAttrs`](throughline.lua#L1797) |
| The Edit task button above a task page | [`throughline.taskbar`](throughline.lua#L6101) |
| Reading a page through the editor when it is open | [`tl.read`](throughline.lua#L719) |
| Writing a page through the editor when it is open | [`tl.write`](throughline.lua#L724) |

## Projections

A projection is a plain link to a task page, such as `- [[Tasks/rerun-load-test|rerun the load test]]`. In the editor, the link shows the task's state icon in front of its text and, when the task has one, its due date after it, red once past. Clicking the text opens the page. Clicking the icon or the date opens a small panel for editing the task in place: its state, its due and scheduled dates, the task it is blocked by, its progress, and Delete task page.

![Projections on a project page](docs/explainer/projections.png)

![The panel a projection's icon opens](docs/explainer/task-popover.png)

### How it works

Drawing the icons. [`tl.markLinks`](throughline.lua#L5676) finds every wiki link in the editor's main area. For each one it asks [`tl.stateOf`](throughline.lua#L5618) for the state of the linked page, and [`tl.dueOf`](throughline.lua#L5662) for its due date. A task page's link gets `data-tl-state`, with the name from [`shownState`](throughline.lua#L684); the stylesheet draws the icon from that. It also gets `data-tl-due` with the short date, and `data-tl-late` when the date has passed and the task is still open; the stylesheet draws the date after the link. Links to other pages are left alone.

`tl.markLinks` runs whenever the editor adds elements: when a page opens, when lines scroll into view, when a widget draws. A watcher on the editor, [`tl.onEditorChange`](throughline.lua#L6056), queues it for the next animation frame, so icons appear about a tenth of a second after a page opens. The background tick runs it once a second as well.

The state cache. [`tl.stateOf`](throughline.lua#L5618) builds a map from page name to state, and one from page name to its task, from [`tl.sources`](throughline.lua#L1734). It keeps them in `tl.stateMap` and `tl.sourceMap`; the due date is read from the task when it is asked for. A `page:indexed` listener clears the map when SilverBullet indexes a task page, so a change made by hand or on another device shows within a second of being indexed. A map older than 60 seconds is dropped the next time it is read; there is no timer, so an idle page costs nothing. `tl.markLinks` skips links outside the task folder, so only a page with task links rebuilds the map.

What the index has. Asking SilverBullet for every task takes about a quarter of a second in a space with 5000 of them, and it reads them again after every write. So [`tl.indexed`](throughline.lua#L1626) keeps the answer by page, for tasks and for the few other things Throughline asks for. [`tl.pageChanged`](throughline.lua#L1539) notes each page that is indexed or deleted, also in another tab of the same browser, and only those pages are read again, by [`tl.stored`](throughline.lua#L1563) straight from the index's storage. That layout is SilverBullet's own, so [`tl.checkStored`](throughline.lua#L1582) first compares it with what the index says for one page; when it differs, the pages are asked for with one query instead. After 15 minutes everything is asked for again, in case an event was missed.

Pending changes. A change made by Throughline itself shows at once: [`tl.noteState`](throughline.lua#L5668) puts the new state straight into the map, and records it in `tl.pending`. SilverBullet's index takes a moment to see a write, so until it does, `tl.pending` wins over the index (see [`pendingState`](throughline.lua#L1313)). Without that, an icon would flip back to the old state for a few seconds after every change. Due dates get the same treatment through `tl.pendingDue`. A brand new task page, which the index does not know yet, is added to the map from `tl.pending` too.

Clicks. Listeners for mouse presses and clicks cover the whole document, in the capture phase, so they run before SilverBullet does. The panel opens on the press, in [`tl.onLinkPress`](throughline.lua#L5960): once the editor has focus, a press on a line moves the cursor there and SilverBullet swaps the link for its raw markdown, so a click handler would miss it. The click that follows is swallowed by [`tl.onLinkClick`](throughline.lua#L5972) so the link does not navigate. A marker attribute on `<html>` stops a second registration, because the file runs again on every configuration reload. A press outside an open panel closes it. On a projection, a press within about one link height of the left edge counts as a press on the icon, and a press on the date at the right end counts too; [`projectionHit`](throughline.lua#L5938) decides. It measures the link's line boxes, not its bounding box: a long link wraps, as a `blockedBy` link on a task page's first line often does, and its bounding box then starts at the left of the second line. The icon is in the first box and the date in the last. So any linked task, on a project page or a task page's first line, opens the panel. Both open the panel with [`tl.openTaskPopover`](throughline.lua#L5881). Anything else passes through, and the link navigates as usual.

The panel. [`tl.openTaskPopover`](throughline.lua#L5881) builds plain DOM with `dom.*` and appends it to `<body>`, outside the editor, under the link. SilverBullet offers no way to put controls inside the editor, and elements inserted there would be read back as text, so the panel lives outside it. The top row has one button per configured state; a click calls [`tl.setTaskPageState`](throughline.lua#L1832) and then [`tl.refreshStates`](throughline.lua#L5723), which redraws the links and calls [`tl.syncWidgets`](throughline.lua#L5705) so a board card on the same page moves at once. Below that is the form from [`attrForm`](throughline.lua#L2046), which the board card uses too: Due and Scheduled are `<input type="date">` fields, so the browser's own calendar opens, and Progress is a slider. Each field writes on change through [`tl.setTaskAttr`](throughline.lua#L1859). A change to another page than the open one shows a notification with an Undo button (`changed`), which also keeps the undo in `tl.lastUndo` so Throughline: Undo (`tl.undoLast`, `Ctrl+.` `z`) can run it for 30 seconds after the notification is gone; a write that fails puts the field back, and [`tl.failed`](throughline.lua#L809) outlines the control and gives it the reason as its tooltip. The panel is measured before it is placed, under its task, or above it, or beside it, wherever it fits. In a window too short for all three it takes the larger space above or below and scrolls. It is held by the edge next to the task and is never higher than the room there, so a long blocker does not push it over the task; [`tl.placePopover`](throughline.lua#L5825) also places it again when the window changes size. The task stays in sight, unless it fills the window itself. Its values come from [`tl.taskAttrs`](throughline.lua#L1797), which reads the task page's text rather than the index, so they are current even right after a change. Escape, Done, scrolling, or a click outside closes the panel through [`tl.closePopover`](throughline.lua#L5735).

Blocked by. The form's Blocked by row shows the blocking task's name. Choose… opens SilverBullet's picker over the open task pages and writes `[blockedBy: [[Tasks/x]]]` through [`tl.setTaskAttr`](throughline.lua#L1859); × removes it. While the picker shows, `tl.picking` keeps the panel open. [`linkTarget`](throughline.lua#L1781) reads the page name back from the attribute, whether it comes from the page text or the index, and [`blockedChip`](throughline.lua#L1940) draws the blocked-by chip, with the blocker's name, on board cards and Focus rows, struck through once the blocker's state is closed. [`tl.titleOf`](throughline.lua#L5650) gives the blocker's task text from the state cache.

![The Blocked by row in the panel](docs/explainer/blocked-by.png)

Progress. [`taskProgress`](throughline.lua#L1904) gives a task's progress in percent: its `[progress: n]` attribute if it has one, else the share of its subtasks that are done, cancelled ones left out. Done is by the state or, as on the board, by a `done:` attribute (`tl.taskCategory`). `subtasksByPage` gathers those once per board: the tasks nested on the page, and the task pages whose `partOf` names it, with their own subtasks. `tl.percentOf` reads the number, also from `60%`. The slider writes `[progress: n]`; its × removes the attribute, so the task goes back to counting subtasks.

| Piece | Code |
| --- | --- |
| Drawing state and due date on every projection link | [`tl.markLinks`](throughline.lua#L5676) |
| The editor watcher that runs it at once | [`tl.onEditorChange`](throughline.lua#L6056) |
| The state and due-date cache | [`tl.stateOf`](throughline.lua#L5618) |
| A task page's due date | [`tl.dueOf`](throughline.lua#L5662) |
| Recording a state Throughline just wrote | [`tl.noteState`](throughline.lua#L5668) |
| Preferring a just-written state over the index | [`pendingState`](throughline.lua#L1313) |
| Click handling for the icon, the date and the text | [`tl.onLinkClick`](throughline.lua#L5972) |
| The editing panel | [`tl.openTaskPopover`](throughline.lua#L5881) |
| Closing it | [`tl.closePopover`](throughline.lua#L5735) |
| Date and progress fields | [`attrForm`](throughline.lua#L2046) |
| Reading a link-valued attribute | [`linkTarget`](throughline.lua#L1781) |
| The blocked-by chip | [`blockedChip`](throughline.lua#L1940) |
| A task page's task text | [`tl.titleOf`](throughline.lua#L5650) |
| Progress of a task | [`taskProgress`](throughline.lua#L1904) |
| Redrawing links and widgets after a change | [`tl.refreshStates`](throughline.lua#L5723) |
| Moving board cards and Focus rows after a change from the panel | [`tl.syncWidgets`](throughline.lua#L5705) |
| The panel's stylesheet | [Task popover block](Throughline.md?plain=1#L8017) |

## Making, promoting and deleting task pages

Put the cursor on a task and run `Throughline: Make task page`, or type `/task`. Throughline asks for the page name; the prompt says the name it suggests, made from the task text, and Enter takes it. The task and its subtasks move to a new page in the task folder, and a projection takes their place. Promote subtask does the same for a subtask on a task page, and the new page records its parent. Delete task page removes the page and every projection of it, after it lists where they are.

![Make task page asks for the page name](docs/explainer/make-task-page.png)

![Delete task page lists the projections it will remove](docs/explainer/delete-confirm.png)

### How it works

`tl.makeTaskPage` starts the flow. It calls `blockAt` with the editor text and the cursor. `blockAt` finds the task line under the cursor and every line below it that is indented further. Lines that the text of the task, or of one in it, goes on over belong to it at any indentation (`tl.readLines` tells which, following Markdown's rules as SilverBullet does). It returns the block's range and indent, its lines with the indent removed, whether the task is nested, and the project of the nearest less-indented line above that links to a project.

The function asks for a page name with `editor.prompt`, unless `/task` has just asked for the task's text: then it takes the suggestion without asking, so an Enter pressed between two prompts cannot land in the page. The field starts empty and the label names the suggestion: an empty Enter takes it, typing gives your own name, Escape cancels. A task with no text is refused. The suggestion comes from `tl.slugFor`. That function takes the task text without links and attributes, lowercases it, and joins words with hyphens. It cuts the name to 40 characters and then adds `-2`, `-3` and so on while a page with that name exists. If the name the user enters already exists, the function shows an error and stops.

Next, `tl.makeTaskPage` finds the project. It checks, in order: a project link in the task's own words, one in its `project:` attribute, the project inherited through `blockAt`, that of the current task page (`tl.projectOfPage`), and then the current page if it is a project page. Links in other attributes, such as `blockedBy`, do not count, nor do those in code or in a comment, which `tl.wordsOf` blanks out first. Of a task page that is its task and else the notes on the page, not its other tasks. When it finds one that the task's words do not link, it adds a link to that project on the task's first line.

The new page gets front matter that hides it from the page tree, then the task block. A nested task on a task page also gets a `partOf` line that points to its parent, so it still counts towards the parent's progress. This is the promotion case. The task in the editor is then replaced by a projection, `- [[Tasks/<name>|<text>]]`, with a blank line after it when what follows, such as a table, would else become part of its text (`tl.needsBlank`). If the project is a different existing page, `appendToList` adds the projection to the project's list. That function places the projection after the last existing projection, or adds a `## Tasks` heading at the end. The project page is read and written with `tl.read` and `tl.write`. Last, the state cache is cleared.

`tl.deleteTaskPage` deletes a page and its projections. Without an argument it uses `taskPageAtCursor`. With a second one, `"keep"` or `"delete"` for the subtasks, it asks nothing and deletes the page at once, with no Undo. `taskPageAtCursor` returns the open page if it is a task page, or else the task page linked on the current line. `tl.deleteTaskPage` scans the link index for pages that link to the target. On each of those pages it counts the list items that start with a link to the target. It then asks for confirmation and lists the pages with their counts. The confirmation is `editor.confirm` with `destructive = true`, which draws Ok in red. After confirmation it does the work that loses nothing first and deletes the page last: it promotes the subtasks if they are kept, then removes the projection lines from each page, then, if the target is the open page, navigates to the index. The page itself is deleted with `space.deletePage` only when Undo is no longer offered, 30 seconds later ([`tl.finishDelete`](throughline.lua#L6749)); until then `tl.deleting` keeps it out of the widgets. Writing a page back right after deleting it races SilverBullet's sync, which can carry the deletion to the server afterwards. Until then the delete is also remembered in clientStore (`throughline.pendingDeletes`, with the pages it changed): if the tab closes first, the next load in that browser offers Undo again for 30 seconds and then deletes the page ([`tl.resumeDelete`](throughline.lua#L6811)). A remembered delete less than 35 seconds old is looked at again later, since it may belong to another open tab. Because that load can be much later, the delete is resumed only if, after a sync (`sync.performSpaceSync`), the page's text is exactly what it was when the delete started and no projection of it exists again, by the same scan as the delete plus a direct read of the pages it took projections from; otherwise the entry is forgotten and the page stays. Undo ([`tl.undoDelete`](throughline.lua#L6775)) cancels the deletion and writes each page that lost a projection back as it was, unless that page changed since. When subtasks were kept, the page is deleted at once and there is no Undo; the confirmation says so. Each step runs inside `pcall`. If one fails, it stops before the delete, so the page and its subtasks stay, and an error notification lists what was already done; if only the delete failed, it navigates back to the page. The deletion reaches the server only at the next sync. Other links to the page stay, as links to a missing page. When the task has subtasks, [`subtaskBlocks`](throughline.lua#L6411) finds each task nested directly under it, with everything nested below and the lines its text goes on over, by the same rule as `blockAt`. [`askAboutSubtasks`](throughline.lua#L6486) then opens one window that asks whether the subtasks become tasks of their own or are deleted too, and a second that confirms the choice, listing them and the projections to be removed (that text wraps; a picker title does not); cancelling either cancels the delete. A task without subtasks gets a single confirmation instead. The board card, the task panel and the command all call the same function, so they behave the same. Kept subtasks go through [`promoteSubtasks`](throughline.lua#L6455): each becomes a task page linked to the deleted task's project and is listed on the project page, as Make task page would do. It notes each write that succeeds, for the error notification.

The commands and the slash command call these functions. Make task page and Promote subtask both call `tl.makeTaskPage`. Delete task page calls `tl.deleteTaskPage` with no argument. `/task` works on any line. It reads the line as indent, an optional list mark, an optional `[state]` and the text, and writes it back as `- [state] text`, keeping a state that was there. An empty line asks for the text first, and a line that is already a projection is refused. Then it calls `tl.makeTaskPage`, telling it to take the suggested name when it asked for the text. Throughline's `/task` replaces SilverBullet's own.

| Piece | Code |
| --- | --- |
| Making a task page, and promoting a subtask | [`tl.makeTaskPage`](throughline.lua#L6294) |
| Finding the task block under the cursor | [`blockAt`](throughline.lua#L6255) |
| Suggesting a page name from task text | [`tl.slugFor`](throughline.lua#L6197) |
| Adding a projection to a project's list | [`appendToList`](throughline.lua#L2929) |
| Choosing the task page for a delete | [`taskPageAtCursor`](throughline.lua#L6381) |
| A task page's subtasks | [`subtaskBlocks`](throughline.lua#L6411) |
| Asking what happens to them | [`askAboutSubtasks`](throughline.lua#L6486) |
| Making them tasks of their own | [`promoteSubtasks`](throughline.lua#L6455) |
| Deleting a task page and its projections | [`tl.deleteTaskPage`](throughline.lua#L6647) |
| The commands | [`command.define`](throughline.lua#L6845) |
| The `/task` slash command | [`slashCommand.define`](throughline.lua#L6860) |

## The board

The board is a widget. Put `${throughline.board()}` on a project page and it draws one column per open state. Each card is one of the project's task pages. Expand a card to set its state, dates, blocker and progress; View full task opens the task page. A closed card's title shows at most two lines; open, it shows in full. Drag a card to another column to change its state, or to a new place in the same column to change its order.

![A project board](docs/board.png)

### How it works

[`tl.board`](throughline.lua#L3426) takes the project, which defaults to the page it sits on. It gathers the project's tasks and sorts them. The order follows the project page's own list of task links, read by [`listOrder`](throughline.lua#L2899), which keeps the first position of each link. Links in the project's updates do not count (`tl.updateLines`). Tasks the list leaves out come after the listed ones, earliest due first, then by page name.

Next, `tl.board` makes one column for each distinct column key among the open states. A card goes into the column its state maps to through [`tl.columnOf`](throughline.lua#L649). Each column comes from [`column`](throughline.lua#L3315). It has a head with the state icon, a count, and a list of cards. The Done column is different. It holds the closed tasks, and [`column`](throughline.lua#L3315) folds it inside a `details` element that shows "N closed".

Each card comes from [`card`](throughline.lua#L2568). The card is a `details` element. Its summary holds the state icon, the title and the chips, from [`cardChips`](throughline.lua#L2407). The chips are the due and scheduled dates, each with an icon the stylesheet draws, and a progress ring when the task has subtasks or a `[progress]` value, from [`progressChip`](throughline.lua#L1927). [`dateChips`](throughline.lua#L2278) marks a due date as overdue when it has passed and either date as today when it is today, unless the task is closed. A passed scheduled date is left plain. The dates and progress were made safe when the tasks came from the index: `tl.cleanAttrs`, called by `cleanTasks`, leaves an ISO date and a number, or nothing, and keeps in `written` what was written another way. A value that could not be read gets a chip of its own from `tl.oddChip`. The title is drawn by `tl.titleElement`, with the same Markdown rules as a Focus row. The project is not a chip: every card on a board belongs to the board's project. [`projectOf`](throughline.lua#L2299) still records it on the card.

A card's state changes by dragging (below), or anywhere else on the page: from the task list's panel, or from a Focus row. [`tl.syncWidgets`](throughline.lua#L5705) compares each card's `data-state` with the cached state and moves the card when they differ, through [`placeCard`](throughline.lua#L2681). That function moves the card element into the column of the new state, updates its icon and attributes, and recounts both columns with [`tl.recount`](throughline.lua#L2665). It runs right after Throughline changes a state from a projection's panel. A change made anywhere else reaches the board when SilverBullet rebuilds it after indexing the task page. [`tl.moveCard`](throughline.lua#L2726) is `placeCard` on every card of the task, since one task can show on more than one board, plus the write to the task page.

The card body is built the first time the card opens, in the card's `toggle` handler, so drawing a board reads no task page. SilverBullet rebuilds the board whenever a page with a task in it is saved, or the project page while it is open, about half a second after the write, Throughline's own writes included. So the handler also records the card as open or closed in `tl.openUI`, keyed by the board's project and the task page, and the next build draws it open; the browser then fires `toggle` for it, which fills it the same way. The board's Done fold, project cards on the overview and Focus sections are remembered the same way, with [`openAttr`](throughline.lua#L406) and [`noteOpen`](throughline.lua#L414). A state button or a form control in the card also records itself in `tl.lastUsed`, so the rebuilt card gives it keyboard focus back. Between the two the focus is nowhere, where SilverBullet would give a key to the editor, so `tl.dropKey` drops such keys for up to two seconds. A rebuilt board is a new element at its first column, so `tl.boardScroll` keeps how far each board on the open page was scrolled sideways, and `tl.keepScroll` puts the new one there before it shows. It starts with one button per state, from [`stateButtons`](throughline.lua#L1974), the same row the projection panel shows: pressing one moves the card through `tl.moveCard`, which is how a state changes without a drag, on a touch screen or from the keyboard. Below it is the date, blocker and progress form from [`attrForm`](throughline.lua#L2046), the same one the projection panel uses, with the blocking task shown as a link to it; after a change, [`tl.refreshCard`](throughline.lua#L2701) redraws the chips of every card of the task from the page. The task's notes and subtasks stay on its page: the body ends with a View full task button and a Delete button. Subtasks still come from the index through [`subtasksByPage`](throughline.lua#L2337), for the progress ring: the tasks inside the list item of the page's task, not those of other lists there. A task page can also be a subtask, by its `partOf`. That query is on all pages, which would rebuild the board at every save, so `subtasksByPage` asks it through an event, whose queries SilverBullet does not count as the board's.

The To do column ends with a New task button. [`tl.newTaskCard`](throughline.lua#L3298) asks for the task text. It writes a task page named by [`tl.slugFor`](throughline.lua#L6197), with the task in the column's drop state and a link to the project, and the same frontmatter Make task page uses, [`TASK_PAGE_FRONTMATTER`](throughline.lua#L1207). It adds the projection to the project page's list with [`appendToList`](throughline.lua#L2929), then builds the card with [`card`](throughline.lua#L2568) and appends it to the column, so the card shows without a reload. The page and the projection are written by `createTask`, which Throughline: New task uses too: that command asks for the text and then picks the project, with "No project" first, and stays on the current page. `tl.newTask` with the text as an argument asks nothing and returns the task page's name, or nil and the reason.

A column that holds a backlog state, To do by default, has a Hide backlog button in its header. [`tl.toggleBacklog`](throughline.lua#L3262) puts the class `tl-hide-backlog` on every board on screen, and the stylesheet then hides every card whose `data-cat` is `backlog`. The choice is saved once for all projects in the browser with `storeSet`, and [`tl.board`](throughline.lua#L3426) reads it back when it draws the board. While cards are hidden the button reads "Show backlog (n)". [`tl.recount`](throughline.lua#L2665) keeps that number right as cards move, and [`tl.moveCard`](throughline.lua#L2726) updates a card's `data-cat` when its state changes.

![Hide backlog and New task in the To do column](docs/explainer/board-todo.png)

Dragging starts on the card. The drag carries the task page name. While a card hovers over a column, [`tl.placeMarker`](throughline.lua#L3163) puts a marker line before the first card whose middle is below the pointer. Without such a card, the marker goes at the end. Columns that are folded, such as Done, show no marker.

![While dragging, a line shows where the card will land](docs/explainer/board-drag.png)

The drop calls [`tl.dropCard`](throughline.lua#L3190). It looks everything up on the board it was dropped on, since a page can show several boards, and ignores a card from another board. It moves the card to the marker. It notes the cards on either side of the marker. If the column changed, it sets the new state through [`tl.moveCard`](throughline.lua#L2726). Then it calls [`tl.reorder`](throughline.lua#L3023) with the project. [`tl.reorder`](throughline.lua#L3023) moves the card's line in the project page to just before the card below it, else just after the card above it, else to the end of the task list. If the task is not listed at all, it adds a line for it. `listedOn` says which line lists a task: under the Tasks heading the first list item with only the link (`tl.onlyLink`), else the first one there with more text, else the first one elsewhere with only the link. Elsewhere an item with more text is a note: it is not moved and nothing is added next to it. Updates and what is nested under a note list nothing. If neither neighbour is listed, it first lists the cards above it in the column, each after the one above it, as a listed card always shows before the others. A card dropped in the Done column changes only its state: that column is sorted by the day a task was closed (`tl.closedOn`). Undo takes back the state and the list, also when one of them is on the open page. The line takes its neighbour's kind of marker, a bullet or a number, with `tl.matchMarker`. A number other than 1 right under text would become part of it; `tl.keepItem` makes it 1. If no neighbour was found and the task is already listed, the list does not change. The card's `dragend` handler calls [`tl.clearMarker`](throughline.lua#L3157) to remove the marker.

The board also changes the project page's look. A second, small `space-lua` block at the end of `Throughline.md` calls `tag.define` for the `project` tag. It gives every project page an icon, taken from the `throughline.projectIcon` setting defined in the same block, and the class `tl-project-page`. Nothing looks at the icon. A `tag.define` for `project` on `Library/Config` does not change the icon, because that page runs first and this block then overwrites it; the setting works for the same reason. The block is a boot block (`-- boot: true`), so the first index on a fresh client already sees it, and SilverBullet applies the class when it indexes the page; no code runs for it when a page opens. SilverBullet puts the class on the page name in the top bar, `#sb-current-page`, and on links to the page, not on `<body>` as its documentation says (3.0.1). The stylesheet therefore hides the Linked Tasks and Linked Mentions panels under `body:has(#sb-current-page.tl-project-page)`. That block is not in `throughline.lua`, which holds only the main block.

| Piece | Code |
| --- | --- |
| Board widget | [`tl.board`](throughline.lua#L3426) |
| Column | [`column`](throughline.lua#L3315) |
| Card | [`card`](throughline.lua#L2568) |
| Date chips | [`dateChips`](throughline.lua#L2278) |
| A card's project | [`projectOf`](throughline.lua#L2299) |
| Subtasks | [`subtasksByPage`](throughline.lua#L2337) |
| Card chips | [`cardChips`](throughline.lua#L2407) |
| Progress ring on a card | [`progressChip`](throughline.lua#L1927) |
| Showing a card in a new state | [`placeCard`](throughline.lua#L2681) |
| Moving cards after a change from a projection's panel | [`tl.syncWidgets`](throughline.lua#L5705) |
| Redrawing a card's chips | [`tl.refreshCard`](throughline.lua#L2701) |
| State change | [`tl.moveCard`](throughline.lua#L2726) |
| Column counts | [`tl.recount`](throughline.lua#L2665) |
| Board order | [`listOrder`](throughline.lua#L2899) |
| Reorder the project list | [`tl.reorder`](throughline.lua#L3023) |
| New task button | [`tl.newTaskCard`](throughline.lua#L3298) |
| Hide backlog button | [`tl.toggleBacklog`](throughline.lua#L3262) |
| Backlog and New task (CSS) | [Hide backlog block](Throughline.md?plain=1#L7596) |
| Clear the drop marker | [`tl.clearMarker`](throughline.lua#L3157) |
| Place the drop marker | [`tl.placeMarker`](throughline.lua#L3163) |
| Drop | [`tl.dropCard`](throughline.lua#L3190) |
| Project page class and icon | [`tag.define`](Throughline.md?plain=1#L8348) |
| Hide the panels (CSS) | [`#sb-current-page.tl-project-page`](Throughline.md?plain=1#L8160) |
| Board (CSS) | [Board block](Throughline.md?plain=1#L7500) |

![An expanded card: state, dates, blocker and progress](docs/explainer/board-card-open.png)

## Project status, updates and health

A project is a page tagged `project`. Its `status` frontmatter sets where it stands. Its `## Updates` section holds dated updates with a health word. The project card shows the newest health. The health turns stale when the newest update is old.

### How it works

[`tl.projectList`](throughline.lua#L3544) returns every page tagged `project`, except pages under `Library/`. It asks the index for the tag with `index.pages("project")`, so its cost follows the number of projects, not of pages. [`tl.statusOf`](throughline.lua#L3554) matches the page's `status` against the configured statuses. It compares the status key or the label, ignoring case. A page with no status counts as the first started status. A status that matches nothing gets a section of its own, marked as unknown.

Updates are headings of the form `### 2026-10-19 [health: at-risk]`. SilverBullet indexes every heading with its attributes, so [`indexedUpdates`](throughline.lua#L3614) gets the date and health of every project's updates from one query, without reading any page. It returns them newest first, per page. [`tl.updatesOf`](throughline.lua#L3591) reads the same headings from a page's text, and keeps the text under each one. Both leave out a heading whose day does not exist. The overview needs that text only for the latest update in an open card, so it reads the page when a card opens, or when a card is drawn open. Each health word goes through [`normHealth`](throughline.lua#L3534). That function lowercases the word and turns spaces and underscores into hyphens. It also maps `ontrack`, `atrisk` and `offtrack` to their hyphenated forms.

[`tl.healthOf`](throughline.lua#L3633) decides what the health pill shows. A completed or canceled project shows "No update expected". A project with no updates shows "No updates". For a started project, an update older than twice the update cadence shows "Update missing". An update older than the cadence is stale, and the pill still shows its health. Any other update shows its health. The cadence is the `throughline.updateDays` setting, which defaults to 7 days.

Changing a status goes through [`tl.setProjectStatus`](throughline.lua#L3761). It reads the page and passes the text to [`frontmatterSet`](throughline.lua#L3738). That function replaces the `status` line. It adds the line if the frontmatter has none, and it adds a frontmatter block if the page has none. Then the page is written back.

| Piece | Code |
| --- | --- |
| Project list | [`tl.projectList`](throughline.lua#L3544) |
| Status lookup | [`tl.statusOf`](throughline.lua#L3554) |
| Health word | [`normHealth`](throughline.lua#L3534) |
| Update dates and health | [`indexedUpdates`](throughline.lua#L3614) |
| Update text from the page | [`tl.updatesOf`](throughline.lua#L3591) |
| Health shown on the card | [`tl.healthOf`](throughline.lua#L3633) |
| Frontmatter edit | [`frontmatterSet`](throughline.lua#L3738) |
| Status write | [`tl.setProjectStatus`](throughline.lua#L3761) |

## Time logging

Any list item or task that links to a project can carry a time, such as `[time: 2h30m]`. The overview adds these times for each project. An expanded card shows the time for this week, for the last four weeks, and in total.

### How it works

[`timeEntries`](throughline.lua#L3815) collects every item with a `time` value, from the index. It reads both list items and tasks. Each entry is counted once, by its reference. The day of an entry is its own `date`. Without one, the day is the date in the name of its page, which suits journal pages.

[`minutesOf`](throughline.lua#L522) turns the text into minutes. It reads text such as `2h30m`, `1h30`, `1.5h`, `1,5h` and `45 min`. A bare number counts as hours when no unit is present. Text it cannot read from start to end counts as no time: the expanded card shows such entries under "Time not counted".

[`projectData`](throughline.lua#L3857) adds up the minutes for each project it counts. It uses [`weekStart`](throughline.lua#L497) to find the Monday on or before today. Entries from that Monday on count as this week. Entries from the last 28 days count as the four-week figure. Days after today count in neither. Every entry counts toward the total. The overview's stat cells show these three figures through [`fmtMinutes`](throughline.lua#L542). That function shows a dash for zero, then minutes, then hours, then hours and minutes.

| Piece | Code |
| --- | --- |
| Time entries | [`timeEntries`](throughline.lua#L3815) |
| Minutes from text | [`minutesOf`](throughline.lua#L522) |
| Week start | [`weekStart`](throughline.lua#L497) |
| Totals per project | [`projectData`](throughline.lua#L3857) |
| Display | [`fmtMinutes`](throughline.lua#L542) |

## The projects overview

The overview is a widget. Put `${throughline.projects()}` on a page and it shows every project as a card. Cards sit in sections by status. Done and Dropped stay hidden until you press Show completed. Click a card's name to open the project. Click anywhere else on the card to expand it. The expanded card shows the latest update, the status dropdown and the numbers.

![The projects overview](docs/projects.png)

### How it works

[`tl.projects`](throughline.lua#L4194) builds the overview. It takes the board columns from [`boardColumns`](throughline.lua#L3913) and the data for each project from [`projectData`](throughline.lua#L3857). Each project's data comes with its status, updates, health, task counts, progress and time.

The cards sort in a fixed order. A project that the current page links to comes first, in the order of those links. [`mentionOrder`](throughline.lua#L3802) reads that order from the page's links. The other projects follow by next due date, then by title.

The cards then go into sections, one for each configured status. Each status gets a section, even when it has no cards, and the stylesheet hides an empty one. Unknown statuses get a section too. The sections sort by category through [`categoryRank`](throughline.lua#L4109). Sections for completed and canceled statuses carry the class `tl-psection-closed`. The stylesheet hides those sections unless the widget also has the class `tl-show-closed`.

[`projectData`](throughline.lua#L3857) counts the tasks linked to each project. It sorts the tasks and time entries by the projects they link to in one pass, through [`byLinkedPage`](throughline.lua#L3837), instead of going through every task once per project. It counts them per board column, and it counts open, done and canceled tasks. An open task that is due before today is overdue. An open task due within 7 days is due soon. The next due task is the earliest open task with a due date. Progress is the done share of all tasks except canceled ones, rounded to a percent. The last activity is the newest change to the project page or to one of its task pages. A task carries its page's `pageLastModified`, so no page list is needed for it.

[`projectCard`](throughline.lua#L4058) draws each card. The collapsed card shows the category icon, the name, the health pill from [`healthPill`](throughline.lua#L3926), the progress ring from [`progressRing`](throughline.lua#L3937), an overdue chip, and a count per board column. The expanded half is built by [`projectBody`](throughline.lua#L4003) when the card first opens, in its `toggle` handler, as board cards do; a card drawn open (remembered in `tl.openUI`) builds it at once. It shows the latest update and a grid of figures from [`stat`](throughline.lua#L3976). The grid holds the status dropdown from [`statusSelect`](throughline.lua#L3951), and it lists progress, open, overdue, due soon, next due, the three time figures, the update count and last activity. The card ends with Open project and Post update buttons.

Changing the status in the dropdown calls [`tl.changeProjectStatus`](throughline.lua#L4123). It writes the new status with [`tl.setProjectStatus`](throughline.lua#L3761). Then it moves the card element into the grid of its new section and updates its category icon. [`tl.recountSections`](throughline.lua#L4162) recounts the sections. It hides any section with no cards, and it updates the number on the Show completed button.

![An expanded project card](docs/project-card.png)

Show completed is a button in the toolbar. [`tl.toggleClosed`](throughline.lua#L4177) switches the class on the widget and saves the choice for the page. The saved value is kept with [`storeSet`](throughline.lua#L393) under a key that holds the page name. [`tl.projects`](throughline.lua#L4194) reads the choice back with [`storeGet`](throughline.lua#L388). A saved choice wins over the `showCompleted` option, which only sets where the page starts. Both store functions catch errors, so a failed save only loses the choice. When that option names a completed or canceled status, the page starts with those shown; when it names no other, they always show and there is no button. The toolbar's count is the number of projects that pass the `status` option.

![Show completed reveals Done and Dropped projects](docs/explainer/show-completed.png)

| Piece | Code |
| --- | --- |
| Overview widget | [`tl.projects`](throughline.lua#L4194) |
| Data per project | [`projectData`](throughline.lua#L3857) |
| Board columns | [`boardColumns`](throughline.lua#L3913) |
| Order from links | [`mentionOrder`](throughline.lua#L3802) |
| Section order | [`categoryRank`](throughline.lua#L4109) |
| Project card | [`projectCard`](throughline.lua#L4058) |
| Health pill | [`healthPill`](throughline.lua#L3926) |
| Progress ring | [`progressRing`](throughline.lua#L3937) |
| Status dropdown | [`statusSelect`](throughline.lua#L3951) |
| Figure cell | [`stat`](throughline.lua#L3976) |
| Status change | [`tl.changeProjectStatus`](throughline.lua#L4123) |
| Section counts | [`tl.recountSections`](throughline.lua#L4162) |
| Read a saved choice | [`storeGet`](throughline.lua#L388) |
| Save a choice | [`storeSet`](throughline.lua#L393) |
| Show completed | [`tl.toggleClosed`](throughline.lua#L4177) |
| Project status icons (CSS) | [Project status icons block](Throughline.md?plain=1#L7380) |
| Projects overview (CSS) | [Projects overview block](Throughline.md?plain=1#L7685) |

## Project commands

Three commands in the command palette act on projects: Throughline: New project, Throughline: Post update, and Throughline: Set project status. A fourth, Throughline: Create demo project, makes a project to look around in. Post update and Set project status act on the open page when it is a project, and otherwise ask you to pick one. If no project exists, they say how to make one. New project asks for a name, and refuses an empty one, one containing `/`, `|`, `[`, `]`, `#`, `@`, `$`, `<` or `>`, one starting with `.` and one ending in an extension such as `.md`.

![Post update asks how the project is going](docs/explainer/post-update.png)

### How it works

[`chooseProject`](throughline.lua#L4309) picks the project for a command. It uses the project it is given, or else the open page. If that page is in the project list, it is used. Otherwise a picker lists the projects.

[`tl.postUpdate`](throughline.lua#L4328) asks for a health: On track, At risk or Off track. It then asks for a line of text. It builds a heading with today's date and the health, followed by the text. It finds the `## Updates` heading and inserts the new update right under it, so the newest update comes first. If the page has no `## Updates` heading, the function adds one at the end of the page. It writes the page and shows a short notice. Given the health and the text as arguments, it asks and shows nothing, and returns the project's name, or nil and the reason.

[`tl.pickProjectStatus`](throughline.lua#L4380) picks a project, then picks one of the configured statuses. It sets the status through [`tl.setProjectStatus`](throughline.lua#L3761) and shows a notice.

[`tl.newProject`](throughline.lua#L4411) asks for a name. It refuses a name `projectNameError` rejects, which covers our own rule (no `/`, `[` or `]`) and what SilverBullet cannot store, and a name that already exists. Otherwise it writes a page in the project folder, named from the input, with the tags `project` and the status `active`. The page gets the board widget and the `## Tasks` and `## Updates` headings. Then it opens the new page. Given the name as an argument, it does not ask or open anything, and returns the page's name, or nil and the reason.

`tl.createDemoProject` writes the pages `demoPages` builds: four project pages in the project folder (Build Silverlineish, Launch party, Garden shed and User guide, one active at risk, one active on track, one paused off track and one done) and their thirteen task pages in `Demo/` in the task folder, with dates counted from today. Between them they use every task state, due and scheduled dates, a blocker, progress, subtasks and a time entry. If any of them exists it writes nothing and says which. Otherwise it writes the task pages, then the project pages, and opens Build Silverlineish. The overview's empty state has a button for it.

The commands are defined at [`command.define`](throughline.lua#L4587). Each one calls the matching `throughline` function.

| Piece | Code |
| --- | --- |
| Project choice | [`chooseProject`](throughline.lua#L4309) |
| Post update | [`tl.postUpdate`](throughline.lua#L4328) |
| Set status | [`tl.pickProjectStatus`](throughline.lua#L4380) |
| New project | [`tl.newProject`](throughline.lua#L4411) |
| Demo project | [`tl.createDemoProject`](throughline.lua#L4575), pages from [`demoPages`](throughline.lua#L4508) |
| Command definitions | [`command.define`](throughline.lua#L4587) |

## The Focus list

The Focus list shows every open task in your space, sorted into sections: Overdue, Doing, Today, On hold, Upcoming, Later and Backlog. Each row has a state icon and a title. A click on the icon of a task page's task opens the task panel, the same as a projection's; on any other task it opens the state picker. A click anywhere else on the row opens the task. The ⋯ button at the end of a row has the same two actions, and rows take keyboard focus.

![The Focus list](docs/focus.png)

![Clicking the icon of a task on another page opens the state picker](docs/explainer/focus-row-picker.png)

### How it works

The rows, sections, folding, ⋯ menu and keyboard handling are SilverBullet's own: a `widget.new` with `presentation.mode = "tree"`. Throughline gives it the rows and adds the header, the filter bar and the look. The projects overview is not built this way, because a tree row has no room for a project's stats sheet.

[`tl.focus`](throughline.lua#L5584) returns a widget whose `content` is [`focusFrame`](throughline.lua#L5455), so the list is built again each time it comes on screen; SilverBullet stops the tree when it scrolls away. `focusFrame` starts from the widget's options, and `project = "this"` means the page the list sits on. It also reads any filter this browser remembers for that page and id. The next section covers the filter.

[`tl.shownTasks`](throughline.lua#L5468) picks the tasks of one page. `Library/` pages and closed tasks are left out. A task on a task page stays only when it is the page's source task or has a date, so undated subtasks stay off the list. It also returns the page's source task.

[`focusSection`](throughline.lua#L4627) picks the one section a task belongs to. It checks in this order:

1. Overdue, when the due date is before today. A scheduled date is when work can start, so a passed one does not make a task overdue.
2. Doing, when the task's category is `active`.
3. Today, when the due date is today or the scheduled date is today or earlier. A task that is already active stopped at step 2, so it stays in Doing.
4. On hold, when the category is `held`.
5. Upcoming, when the earlier of the two dates falls within the upcoming window.
6. Backlog, when the category is `backlog`.
7. Later, for everything else.

Dates come before the category check at step 6, so a backlog task that is due still appears. The section list and its labels are in [`focusSections`](throughline.lua#L4607). Backlog and Later start folded: [`foldByDefault`](throughline.lua#L5439) writes that into SilverBullet's own store for the page once, and SilverBullet remembers every fold after it. [`earliest`](throughline.lua#L4617) returns the earlier of two optional dates. It is how a task gets one date from its due and scheduled fields.

[`focusProjectOf`](throughline.lua#L5053) names the project a row belongs to. It takes the first project the task links to. If there is none, it takes the project page the task sits on. For a subtask on a task page, it takes the project that the page's source task links to.

[`focusData`](throughline.lua#L6303) makes the rows. Each has a title, chips for the project, for the page the task is on, and for the dates, and a list of classes: one for the state, which the stylesheet turns into the icon, and one for each thing the filter can match. A task page's own task gets no page chip. A title with Markdown in it is also passed as Markdown, by [`titleMarkdown`](throughline.lua#L5241), and SilverBullet formats it; a plain title skips that work. Inside each section it sorts in three steps. Active tasks come first. Then the earlier date comes first, with undated tasks last. Then the plain task name decides. A section with no task gets no row.

[`focusRows`](throughline.lua#L5411) hands the rows to the tree. SilverBullet calls it when the list appears and again when a task it read changes, and then changes only the rows that differ. Making all rows takes about a third of a second in a space with thousands of tasks, so [`tl.focusPatch`](throughline.lua#L6346) takes the last list and makes only the rows of the pages indexed since, and of tasks blocked by one on those pages. All are made again on a new day, when a project page comes or goes, or when more than 50 pages changed. The Focus panel reads nothing itself: [`tl.loadPanel`](throughline.lua#L7057) looks after an index, 0.3 seconds later when it is the page you type in, and has the panel drawn again when its rows changed.

The tree has one click for a whole row. A listener on the list looks at each click first, and a click on an icon goes to [`tl.pickRowState`](throughline.lua#L4800) instead. A click on a row opens the task page for a source task, and the task's line for any other task.

Changing a state works in place. For a task page's own task, [`tl.pickRowState`](throughline.lua#L4800) opens the task panel under the icon; opened from the keyboard, the panel's current state gets focus, and Escape gives it back to the row. For any other task it opens the state picker and calls [`tl.setTaskStateAt`](throughline.lua#L4728) with the position from the index. On success, the row's icon changes at once, and a notification offers Undo when the task is on another page. SilverBullet updates the list once it has indexed the change, and the row moves to its new section.

[`tl.setTaskStateAt`](throughline.lua#L4728) checks the position first. The index can give a stale position after an earlier line on the page changes length. The check passes when the line at that position is a task line whose text contains the first 30 characters of the task's name. When the check fails, the function scans the page for the first task line that contains those characters. If it finds none, it returns `nil` and the reason, which the caller shows. Otherwise it writes the new state with SilverBullet's `object.update`, as `tl.setTaskPageState` does, and returns the state the task had.

The styling for the list is in the [`Focus list`](Throughline.md?plain=1#L7888) CSS block.

| Piece | Code |
| --- | --- |
| Section keys and labels | [`focusSections`](throughline.lua#L4607) |
| Earlier of two optional dates | [`earliest`](throughline.lua#L4617) |
| Section for one task | [`focusSection`](throughline.lua#L4627) |
| The open tasks of a page | [`tl.shownTasks`](throughline.lua#L5468) |
| Project a row belongs to | [`focusProjectOf`](throughline.lua#L5053) |
| The rows, sorted into sections | [`focusData`](throughline.lua#L6303) |
| What the find box leaves | `tl.findInFocus` |
| Rows of Find task | `tl.findRows` |
| The panel beside the page, and what it keeps between pages | `view.define`, `tl.mountPanel`, `tl.keepPanelFolds` |
| Rows for the tree | [`focusRows`](throughline.lua#L5411) |
| Later and Backlog start folded | [`foldByDefault`](throughline.lua#L5439) |
| The list: header, filter bar, tree, clicks | [`focusFrame`](throughline.lua#L5455) |
| The widget | [`tl.focus`](throughline.lua#L5584) |
| Icon click: task panel, or state picker and row update | [`tl.pickRowState`](throughline.lua#L4800) |
| Write a state, re-checking the line | [`tl.setTaskStateAt`](throughline.lua#L4728) |
| Focus list styles | [`Focus list`](Throughline.md?plain=1#L7888) |

## Focus filters

The bar above the Focus list has five dropdowns: project, state, when, tag and source. While one is set, it has a Reset button too. Choosing a value hides the rows and sections that do not match, and the counts change. The browser remembers the choice for each page, so the filter is still there after a reload.

![The Focus list filtered to one project](docs/explainer/focus-filtered.png)

### How it works

[`focusFilters`](throughline.lua#L5079) builds the bar from what the list holds. The project dropdown offers the projects in use, a starting project even if no open task has it, and "No project". The state dropdown offers the open states, grouped with the categories. The when dropdown has fixed choices. A state, category or date the filter is set to is added to them when it is missing. The tag and folder dropdowns offer only tags and folders in use. [`sortedKeys`](throughline.lua#L5066) gives those sets in alphabetical order. Each dropdown comes from [`filterSelect`](throughline.lua#L5027). Its `onchange` calls `applyFilter` and asks it to remember the choice.

A filter is a table with five keys, listed in [`filterKeys`](throughline.lua#L4826). [`encodeFilter`](throughline.lua#L4828) writes it as `key=value` lines. [`decodeFilter`](throughline.lua#L4834) reads those lines back and drops empty values. The widget stores its starting filter in this form, and the browser stores the remembered one in this form.

The state dropdown uses a prefix. `s:DOING` matches one state, and `c:held` matches a category. The when dropdown matches words. [`whenTokens`](throughline.lua#L4674) gives each row the words it qualifies for: `overdue` (the due date has passed), `today` (due today, or scheduled today or earlier, as in the Today section), `week` (within 7 days), `month` (within 30 days), or `undated`. A task due tomorrow gets both `week` and `month`. For the source key, the folder comes from [`folderOf`](throughline.lua#L4665), which returns the top-level folder of a page, or an empty string at the top level.

[`facetsOf`](throughline.lua#L4846) lists everything a task can be matched on, as `key=value` strings in the filter's own words, and [`facetClass`](throughline.lua#L4864) gives each string a short class name. The rows carry those classes. [`applyFilter`](throughline.lua#L4932) then filters by writing one small style sheet, from [`filterCss`](throughline.lua#L4913): hide every row without all the wanted classes, hide sections with no row left, and show each section's count. Rows are neither rebuilt nor looped over. The numbers come from [`filterCounts`](throughline.lua#L4889), which counts tasks rather than rows, because the rows of a folded section are not on the page. When nothing is left, the list says "Nothing matches". When asked to remember, `applyFilter` stores the filter for this list.

Reset goes back to the starting filter and clears the stored one.

The remembered filter lives under the key `throughline.focus:` followed by the list's key. The list's key is the page name, then `#`, then the `id` option. Each page and each id keeps its own filter. [`storeGet`](throughline.lua#L388) and [`storeSet`](throughline.lua#L393) wrap the browser's client store in `pcall`. If the store fails, reading gives `nil` and writing does nothing. The filter is then simply not remembered.

The filter bar is drawn when the rows arrive, and again only when a project, tag or folder comes into use or goes out of use, but not while one of its dropdowns has focus. A chosen or starting value that no open task has stays in its dropdown.

| Piece | Code |
| --- | --- |
| Filter keys | [`filterKeys`](throughline.lua#L4826) |
| Filter table to text | [`encodeFilter`](throughline.lua#L4828) |
| Text to filter table | [`decodeFilter`](throughline.lua#L4834) |
| Date words for a row | [`whenTokens`](throughline.lua#L4674) |
| Top-level folder of a page | [`folderOf`](throughline.lua#L4665) |
| What a task can be matched on | [`facetsOf`](throughline.lua#L4846) |
| Tasks left by a filter, per section | [`filterCounts`](throughline.lua#L4889) |
| The filter as a style sheet | [`filterCss`](throughline.lua#L4913) |
| Apply a filter to the list | [`applyFilter`](throughline.lua#L4932) |
| One dropdown | [`filterSelect`](throughline.lua#L5027) |
| Sorted keys of a set | [`sortedKeys`](throughline.lua#L5066) |
| The whole filter bar | [`focusFilters`](throughline.lua#L5079) |
| Read from the browser store | [`storeGet`](throughline.lua#L388) |
| Write to the browser store | [`storeSet`](throughline.lua#L393) |

## The keyboard

Everything in Throughline is text, so the keyboard edits the text. The helpers below cover only what is hard to remember or awkward to type: an attribute's name and format, a blocking task's page name, opening a linked task, and the Focus filters. [KEYBOARD.md](KEYBOARD.md) lists every key.

### How it works

Open task. [`tl.openTaskAtCursor`](throughline.lua#L6391), on `Ctrl+.` `o` (`Cmd+.` `o` on a Mac), takes the first link into the task folder on the cursor line, with [`taskLinkOnLine`](throughline.lua#L6375). That covers a projection and a `blockedBy`. It reads the target page, finds its task line with `taskLineIn`, and opens it with `editor.navigate("<page>@<offset>")`, with the cursor just inside the state brackets. SilverBullet builds command keys into its own keymap, so the chord works in vim's normal mode too. [`taskPageAtCursor`](throughline.lua#L6381), which Delete task page uses, shares the same link parser.

Snippets. `/due`, `/scheduled`, `/progress` and `/blocked` are slash commands that write the same `[key: value]` text you could type. [`taskLineAtCursor`](throughline.lua#L6921) makes sure the cursor is on a task line, and refuses a projection, whose task lives on another page. [`attrSnippet`](throughline.lua#L6938) writes the attribute at the end of the task's text, or over the one that is there, so an attribute never appears twice. For the dates and progress, it keeps a value that is already there and selects it with `editor.setSelection`, so typing replaces it; in vim, insert mode survives the selection. `/blocked` first opens a picker of open tasks by title, from [`openTaskRows`](throughline.lua#L1958), the same list the panel's Choose… uses, and places the cursor after the link.

Filter Focus. [`tl.filterFocus`](throughline.lua#L4969) reads the filter bar of a Focus list on screen: it picks the list when there are several, then loops through two pickers, one for the filter and one for its value, until Escape. The values are the `<option>`s of the widget's own `<select>`s, and the choice goes in through the same `<select>`, so the remembered filter is the same one the mouse sets. A Focus list off screen is not drawn, so the command asks you to scroll to it. Nothing here runs until you call it: no key listener, no tick and no render work.

| Piece | Code |
| --- | --- |
| Open the task on this line | [`tl.openTaskAtCursor`](throughline.lua#L6391) |
| The task link on a line | [`taskLinkOnLine`](throughline.lua#L6375) |
| The cursor line, if it is a task line | [`taskLineAtCursor`](throughline.lua#L6921) |
| Writing an attribute | [`attrSnippet`](throughline.lua#L6938) |
| Open tasks for a blocker picker | [`openTaskRows`](throughline.lua#L1958) |
| Focus filters from the palette | [`tl.filterFocus`](throughline.lua#L4969) |

## Settings and colours

Settings appear under Throughline in Configuration: Open. Each one is a `config.define` call, and the code reads each one through a small getter.

![Throughline's settings in Configuration: Open](docs/explainer/settings.png)

### How it works

[`config.defineCategory`](throughline.lua#L55) creates the Throughline section in the settings menu. Each setting follows it. Task folder, project folder, update cadence and upcoming window are plain values. The states and project statuses are arrays. Each setting names its menu label and its place in the menu through `ui`.

The state list also feeds the editor. The [loop after the getters](throughline.lua#L234) registers every custom state with `taskState.define`. A state in the `done` or `cancelled` category is marked as done, so SilverBullet draws and completes it the way it does its own states. The built-in `[ ]` and `[x]` states are skipped.

The getters, [`tl.taskFolder`](throughline.lua#L148) and the others on lines 134 to 140, read each setting with `config.get` and a fallback. The two folder getters also trim the value and add a missing trailing slash, so `Projects` cannot match `ProjectsOld/`; they keep the result until the setting changes. The two getters for days take any number, and 7 when the value is none. The rest of the code calls the getters, not the setting keys.

The stylesheet's map comment, at the top of the `space-style` block, lists its parts. There is one look and no theme setting: the colours come from the SilverBullet theme. [Tokens](Throughline.md?plain=1#L7122) define the colours and font as `--tl-*` variables on `html`. Backgrounds, lines, text and the accent are SilverBullet's own variables (`--root-background-color`, `--root-color`, `--subtle-color` and `--ui-accent-color`) or are mixed out of them with `color-mix`, so the browser restyles every widget when the SilverBullet theme changes, without a reload and without any Lua. The status colours are fixed. A second block, under `html[data-sb-scheme="dark"]`, holds the dark status colours and shadows, and raises cards a shade above the page. A status colour used as text goes through a `-text` variable. It has a fixed hue and takes its lightness from the theme's background, with the CSS form `oklch(from …)`, so small text stays readable on a coloured background too. The accent as text keeps the theme's hue and gets a fixed limit: it is never lighter than that in a light theme, or darker in a dark one. That is enough on a light or a dark background; on a mid-toned one it can be under 4.5:1.

[Keyboard, touch and small screens](Throughline.md?plain=1#L8260) holds the focus rings, the larger touch targets, and the phone layout: a board that scrolls one column at a time, Focus rows on two lines, and the task panel as a sheet at the bottom of the screen, or at the top when it would cover its task.

<p>
<img src="docs/projects-dark.png" alt="The projects overview in dark mode" width="49%">
<img src="docs/focus-dark.png" alt="The Focus list in dark mode" width="49%">
</p>

| Piece | Code |
| --- | --- |
| Settings category | [`config.defineCategory`](throughline.lua#L55) |
| Task folder setting | [`config.define`](throughline.lua#L70) |
| Project folder setting | [`config.define`](throughline.lua#L77) |
| States setting | [`config.define`](throughline.lua#L84) |
| Project statuses setting | [`config.define`](throughline.lua#L99) |
| Update cadence setting | [`config.define`](throughline.lua#L113) |
| Upcoming window setting | [`config.define`](throughline.lua#L120) |
| Registering custom states with the editor | [loop after the getters](throughline.lua#L234) |
| Getters for each setting | [`tl.taskFolder`](throughline.lua#L148) |
| Stylesheet map | [stylesheet map](Throughline.md?plain=1#L7110) |
| Colour and font tokens | [`Tokens`](Throughline.md?plain=1#L7122) |

## Shared machinery

This part is for someone reading the code. It covers the background tick, the page-load hook and the helpers that the other sections call. The code map at the top of the Lua block lists the sections in order.

### How it works

The code map, at [the top of the file](throughline.lua#L3), gives the sections in the order they appear. It states two facts that most of the code follows. First, widgets are plain HTML, and SilverBullet rebuilds one whenever data it read changes. When the user acts in a widget, the code updates that HTML in place at once and writes the page; the rebuild follows about half a second later, and keeps what the user had open. Second, the index can lag behind the text. Every write therefore re-reads the page and checks the line it is about to change. The code map also says that everything public hangs off the global `throughline` table, which the file calls `tl`. Widget directives and event handlers reach the code through that table.

The [`cron:secondPassed`](throughline.lua#L6179) listener runs once a second, and returns at once while the tab is hidden. It clears `tl.stateCache`, the cache [`tl.stateTables`](throughline.lua#L572) keeps of the configured states and each state's category: the widgets ask for a state's category several times per task, and reading the configuration each time made the Focus list take most of a second to draw on a space with a few hundred tasks. Then it calls `tl.markLinks`, under `pcall`, which draws each projection link's state. That step writes to the page only when something differs, so the tick stays cheap. Board cards and Focus rows need no step: SilverBullet rebuilds those widgets when a task they show changes.

The tick does not refresh `tl.stateMap`, the cache of task states. A `page:indexed` listener clears it when SilverBullet indexes a page in the task folder, after any write, edit or synced change, and a `file:deleted` listener clears it when a file goes away (on 3.0.1 that event reaches Space Lua both for a delete in the browser and, at the next sync, for one made outside SilverBullet). A map older than 60 seconds is dropped when it is next read. An event that was missed is made up for within 15 minutes, when `tl.indexed` asks for everything again. The next `tl.markLinks` rebuilds it once. `tl.markLinks` asks the cache only about links into the task folder, so a page without task links never rebuilds it.

Overflow. One block of the stylesheet, [Overflow](Throughline.md?plain=1#L8163), keeps long text inside its box everywhere. Collapsed views (a card's front, a Focus row, chips, column and section heads) shorten one-line text with "…", and the element's title attribute holds the full text for hovering. Expanded views (an open card, an open project card, the task panel) wrap text instead, so everything is visible there; long words break anywhere. In a crowded Focus row the dates keep their size and the project, page and blocked-by chips give way. Two exceptions: a closed card's title stops at two lines (an open card shows all of it), and the blocking task's link in an open card or the task panel stops at three lines, with the full name in its title.

The [`editor:pageLoaded`](throughline.lua#L6153) listener calls `tl.markLinks` when a page opens.

The helpers are small. [`splitLines`](throughline.lua#L278) splits text into lines and drops the empty string after a final newline. [`pick`](throughline.lua#L420) wraps SilverBullet's `view.pick` over a list of rows, and [`pickState`](throughline.lua#L691) builds that list from the configured states, with any extra rows at the end. [`today`](throughline.lua#L437) returns the current date as `YYYY-MM-DD`, or `0000-00-00` if the clock fails.

Dates are handled as day numbers. [`dayNumber`](throughline.lua#L453) gives the number of days since 1970-01-01 for an ISO date. [`isoOf`](throughline.lua#L465) turns a day number back into an ISO date. [`addDays`](throughline.lua#L494) adds days to a date. The code comment says this uses plain arithmetic, so it does not depend on what `os.time` supports. [`daysAgo`](throughline.lua#L502) gives the difference in days, and [`ago`](throughline.lua#L508) turns it into words: "today", "yesterday", "N days ago", weeks, or months. It returns "never" for a missing date.

[`tl.plainText`](throughline.lua#L1174) reduces task text to plain words. It removes attribute tokens such as `[due: ...]`. It drops embeds such as `![[shot.png]]`. A link becomes its alias or, without one, the last part of its name, without a heading or position; a link to a project without an alias is dropped, as the project is shown in its own place. The project folder tells which links those are, and `tl.projectPages` the projects elsewhere. `tl.pageOf` gives the page a link names, so a task that links `[[Projects/Website#Goals]]` belongs to Projects/Website everywhere. It then collapses whitespace. The result is used for titles, aliases, slugs and name matching. A title on screen comes from `tl.titleText`: when nothing is left, it is the page's name. `tl.linkTo` writes a list item's link, with a space between brackets in the title that would end the link.

| Piece | Code |
| --- | --- |
| Code map and the two facts it states | [`How this file is laid out`](throughline.lua#L3) |
| Background tick, once a second | [`cron:secondPassed`](throughline.lua#L6179) |
| Page-load hook | [`editor:pageLoaded`](throughline.lua#L6153) |
| Task state cache refresh | [`page:indexed`](throughline.lua#L6130) |
| Split text into lines | [`splitLines`](throughline.lua#L278) |
| Picker over rows | [`pick`](throughline.lua#L420) |
| Picker over states | [`pickState`](throughline.lua#L691) |
| Today's date | [`today`](throughline.lua#L437) |
| ISO date to day number | [`dayNumber`](throughline.lua#L453) |
| Day number to ISO date | [`isoOf`](throughline.lua#L465) |
| Add days to a date | [`addDays`](throughline.lua#L494) |
| Days between two dates | [`daysAgo`](throughline.lua#L502) |
| Days as words | [`ago`](throughline.lua#L508) |
| Task text as plain words | [`tl.plainText`](throughline.lua#L1174) |
