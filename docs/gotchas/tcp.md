# TCP course gotchas

What cost time in the TCP course (some of it from when it was still a separate app) and the rule
that keeps it from happening again. Read the root `gotchas.md` too, which applies to every course.

## JavaScriptCore

- **Top-level `const` and `let` in a script do not become properties of the global object.**
  `context.objectForKeyedSubscript("__net")` returned `undefined` and every simulation failed with
  "undefined is not an object", although Node (`vm.runInContext`) found the name. Rule: whatever
  Swift reads through the global object is declared with `var` (see `Resources/tcp/js/net.ts`).
- **The format of an exception stack differs between engines.** JavaScriptCore writes
  `route@user/router.ts:6:27`; V8 writes `at Router.route (user/router.ts:6:27)`.
  `describeCrash` accepts both, because the engine also runs on Node for quick tests
  (`node tools/tcp/check.mjs <checkpoint>`, `node tools/tcp/sim.mjs`).

## TCP and IP

- **`x >>> 32` in JavaScript does not zero the number**: the shift is taken modulo 32. The `/0`
  route needs a case of its own, both in the reference router and in the engine's.
- **A sender that writes everything and closes before the handshake sends the FIN with the last
  segment.** In the loss scenario, ana is already in FIN_WAIT when it retransmits 1001. Not a bug.
- **The CS 144 receiver does not send a window update when the application reads.** With the window
  at zero, the one that finds out it opened is the sender's 1-byte probe, at every RTO and with no
  exponential backoff. The "Full window" scenario shows this on purpose.

## SwiftUI

- **A screen that does not scroll sets the minimum height of the window, and SwiftUI measures that
  height at the column's minimum width.** In the Pocket Network, the header subtitle had a vertical
  `fixedSize`. At 560 pt, with the scenario picker beside it, it wrapped into many lines, the
  minimum height exceeded the window, and the whole window was centered: the sidebar and the
  inspector went up under the toolbar along with the screen. To find the cause, replace the middle
  screen with a `Color` and see whether the other columns go back into place. Text on a fixed
  screen takes `lineLimit`, never a vertical `fixedSize`: `ScreenHeader` limits the subtitle to 3
  lines, stacks the controls when it does not fit in them, and shows the full text in the tooltip.
- **`scrollTo` does not see `.offset`.** `ScrollViewReader.scrollTo` scrolls to the layout position
  of the view with the id. `.offset` only draws the view somewhere else, without changing the
  layout: a "now" marker positioned with `offset` left the sequence diagram always at the top. To
  mark a point inside scrollable content, put a real spacer (`Color.clear.frame(height:)`) before
  the marker.
- **Legends with `fixedSize` widen the whole screen.** Four labels with `fixedSize()` in an
  `HStack` went past the column width, and the Sender screen became wider than the window, with
  the title cut off on the left. A legend with more than two items goes in a two-column `Grid`.
- **`toolbarBackgroundVisibility(.hidden)` turns off the scroll edge effect.** On macOS 26 the
  toolbar "background" is the edge effect itself. With it hidden, the text of any scrolling screen
  passes under the path in the bar with no blur at all. The right pane stays full height and
  translucent without that modifier: `.inspector` on the `NavigationSplitView` is enough.
  `measuresPane` sets the `.hard` edge.
- **A `WindowGroup` without an `id` opens the app with no window after an update.** Without an
  `id`, the identifier macOS stores to restore the window comes from the view's type, with all the
  scene modifiers. A new modifier changes the type; on the next launch macOS "restores" a window
  with the old name, SwiftUI does not recognize it, and no window opens (the log shows
  `has no restoredWindow, skipping ordering`). Learn Things has
  `WindowGroup("Learn Things", id: "main")` and also registers `ApplePersistenceIgnoreState`
  (`LearnThingsApp.swift`); do not remove either one.
- **The editor's line number margin sits outside the scroll view.** As an `NSRulerView`, with
  horizontal scrolling, the `NSTextView` text was also drawn underneath it, and a transparent
  margin let the code show over the numbers. Now it is a view beside the scroll view
  (`LineNumberGutter`, in `LearnUI`); the `Theme.panel` background and the hairline on the right
  come from the course palette (`Sources/TCPUI/CodePalette.swift`).
- **Colors.** Every text color comes from `Theme`, with light, dark and high-contrast versions
  (`Color.adaptive`, in `LearnUI`). The pairs were measured against the real backgrounds of the
  window (#2E2E2E) and of the cards (#3C3C3C) in dark mode, and against white in light mode: 4.5:1
  at minimum. `Theme.tertiary` does not pass on cards: text that informs something goes in
  `Theme.secondary`.

## Network engine

- **A "who is listening on the port" map stores a list, not one stream.** With
  `listeners.set(port, this)`, the second stream to port 80 took the place of the first and both
  SYNs landed on the same server; ana's data never arrived. It only showed up when a scenario (Rush
  hour) put two clients on the same port. Each SYN goes to the stream of the client that sent it.
- **The connection gives up when it goes past `MAX_RETX`, that is, after the 9th
  retransmission.** The message said "8 retransmissions"; now it counts the ones actually sent.
- **"Random" loss has to be the same on every run.** The challenges draw loss from a hash of the
  frame number (`chance(v.id)` in `net.ts`), never from `Math.random`: that way the student's
  result and the reference's are comparable, and the deadline test does not flicker.
- **A response to HEAD has no body, but it has the Content-Length of the GET.** `webApp` wrote the
  body for any method, and nobody noticed because the client's reader only looks at the response.
  Now `webApp` stops after the headers on HEAD (including on the chunked route), and
  `HTTPMessage.parse(_:answering:)` needs to know the request method: without it, a
  `Content-Length: 231` with no byte after it becomes "incomplete body". A new route in `webApp`
  goes through `respond` or checks `head` before writing the body.
- **The network, the challenges and the HTTP Client run only the pieces that passed
  (`NetworkLab.mine`).** They used to run every piece that had been started (`started`), with the
  code in the editor: a half-done edit broke the network, and a challenge counted as won with a
  piece that did not pass the tests. "Being built" on the map is still the piece that was started
  and has not passed yet; what runs follows the rule in `gotchas.md` (Progress).

## Testing the course from the outside

- **Clicking a sidebar row with the app in the background does not select it** (AXPress lands on
  the cell, and `List` ignores it). To open a screen in a test, use
  `./build.sh run -route tcp/sender` (or `tcp/network`, `tcp/challenges`, `tcp/http-client`,
  `tcp/checkpoint:<id>`, `tcp/reading:<id>`). `-scenario <name>` and `-step <n>` open the Network
  and the Sender at a scenario and a step; in the HTTP Client, `-scenario` picks the request.
- To check an appearance without touching System Settings, add `-appearance light` (or `dark`,
  `light-hc`, `dark-hc`) to the arguments. `-AppleInterfaceStyle` does not work.
- Progress is stored in `~/Library/Application Support/LearnThings/tcp/`, one file per language
  (`progresso.json` in Portuguese, `progress-en.json` in English), and it belongs to whoever uses
  the app: do not delete it or write to it for testing. `-test starter|solution|<file.ts>` runs the
  tests of the open checkpoint (or the challenges, or "My pieces" on the network) with progress in
  a temporary file in `$TMPDIR/LearnThings`. That is the way to see the test panel, the tape and
  the won challenges without clicking anything.
- `-window WxH` opens the window at a size, never below its minimum. Resizing through AppleScript
  asks for accessibility permission, and `-"NSWindow Frame …"` is not read. The size is applied on
  `NSWindow.didUpdateNotification` (`LaunchWindow`): with `open -g` (app in the background) the
  window never becomes main and `didBecomeMain` does not arrive.
- A screenshot taken while JavaScriptCore is still running (`-test` with a short wait) may come out
  without the sidebar icons. Wait a few more seconds before taking it.

## Minimum window

- **A `.frame(minWidth:minHeight:)` smaller than the content's real minimum shrinks nothing: the
  content keeps the size it needs, centered, and the window cuts both sides.** That is how the
  Pocket Network title used to go under the toolbar. To find the real minimum, remove the `frame`
  and open with `-window 100x100`: the window stops at the minimum SwiftUI calculated. The course's
  minimum width comes from the three columns (270 + 560 + 330).
- **The sidebar opens at its minimum width, not the ideal one.** With a 230 pt minimum, "O que um
  TCP real tem a mais" (182 pt of text) came out cut off in Portuguese. The minimum is 270 pt
  (ideal 288, the size in the reference app): that leaves room for the longest title of the two
  languages. A new title longer than that one needs checking again.
- **`ScreenHeader` stacks title and controls when the two do not fit side by side**, beyond the
  fixed `stacksBelow`, which was calibrated on Portuguese: in English "Sender & Retransmission" is
  longer and came out cut off with a wider sidebar. The math uses the width of the whole title
  (measured in a hidden `Text` with `fixedSize`) plus 16 plus that of the controls. The `HStack`
  cannot have a `Spacer` in the middle: that is two 16 spaces, and the math was off by 16 pt.
- **`ViewThatFits` on a screen that does not scroll measures the minimum height with one variant
  and draws another.** The same goes for `layoutPriority` with `frame(minHeight:idealHeight:)`:
  the neighbor is underestimated and the screen overflows. On the fixed screens (Network, Sender)
  the stage height is computed from the window height, read in a `GeometryReader` at the root.
  Inside a `ScrollView`, `ViewThatFits` is safe.
- **To choose between two arrangements by width, measure with `onGeometryChange` and compare with
  a number.** `ViewThatFits` decides by ideal size, and a long subtitle or another nested
  `ViewThatFits` make the ideal exceed any window (screen header, Overview map).
- **A drawing with fixed positions does not shrink: below its design width it is scaled down as a
  whole** (`ShrinkToFit`), instead of letting the cards leave the stage.
- **A sidebar footer in `safeAreaInset` lets the last row of the list show under it when the
  window is short.** List and footer in a `VStack`, with a hairline between them.
- **`backgroundProminence` did not reach the rows of a `List` with selection, and in light mode
  the tag colors became unreadable on the system blue.** The event list draws its own selection
  with a veil (`Theme.selection`) in `listRowBackground`. In the sidebar, the counters take
  `rowTint`, which turns white on the selected row.

## Verifying the exercises

- **A solution that passes does not prove the test is any good.** `WrongAnswerTests` replaces a
  snippet of the solution with a plausible mistake and requires some test to fail. When the
  solution changes, the test reports that the snippet is gone; when you create a new test in the
  course, add the wrong answer it catches.
- **`navigationSplitViewColumnWidth` only works at the root of the column.** It was on the `List`,
  inside a `VStack` with the footer, and was ignored: on a first launch the sidebar came out at
  144 pt with the names cut off. On a machine with saved state the bug does not show; it was seen
  in the VM, with the app opened for the first time.
- **Resetting progress also forgets what is in memory.** The open sessions and the Challenges
  results with the student's pieces (`ChallengeBoard.forgetMine`), otherwise the screen keeps
  showing the verdict of code that no longer exists.
- **Screenshots are PNG, not JPEG.** JPEG has no transparency, and the window's rounded corners
  come out with a white background around them. The README ones are 1440 px wide (`sips -Z 1440`
  on the 2880 px Retina shot, which was over 1 MB). Arguments that have worked for shooting the
  course: `-route tcp/sender -scenario perda -step 64`, `-route tcp/network -scenario perda -step
  30`, `-route tcp/challenges -test solution`, `-route tcp/reading:conexao`, `-route
  tcp/http-client -scenario http-binary` (or `http-chunked`). Move the VM's progress folder out of
  the way first, otherwise Portuguese shows up with counters English does not have. With the VM
  screen asleep, the window does not appear: move the mouse first and leave a `caffeinate -d`
  running.
- **In the VM, consecutive captures fail every other time** ("could not create image from
  window"): `winid` finds the window of the app that just closed. Try again up to six times or so,
  one second apart.
- **Check with the system's "Increase contrast" turned on too**, not only with `-appearance
  light-hc`: the selection blue darkens and the soft scroll edge disappears. Colored icons and
  badges in the sidebar use `rowTint`, which turns white on the selected row
  (`backgroundProminence == .increased`). A fixed header above the list is a `safeAreaBar` with a
  hard edge: as a `safeAreaInset`, the list scrolled under it and the texts overlapped.
- **In dark mode with "Increase contrast"**, the system leaves the text and icon of the selected
  row in a washed-out light blue. Every sidebar row label takes `whiteWhenSelected()`, and so does
  the icon: it does not inherit the `Label` style, nor obey `.tint`. Outside the selection the
  modifier changes nothing, so the system color still applies. You only see it with the VM's system
  in dark mode; `-appearance dark` alone shows the same bug.

- **Before strengthening a test, see whether the variation is not equivalent to the solution.** In
  `TCPSender`, computing the window edge from `next` when nothing is outstanding passes everything
  because, with nothing outstanding, `next` and `acked` are equal. In `NetworkInterface`, not
  deleting the answered request changes nothing either: it expires well before the cache entry.
- **A window that shrinks only catches the mistake if enough data is left over.** `slice(0, -5)`
  on 4 bytes gives nothing and the mistake passes; the test writes 20 bytes so that the negative
  space sends something.

## Two languages

- **The initial language comes from `Locale.preferredLanguages` (`AppLanguage.resolve`), and it
  can be tested without touching Settings:** `-AppleLanguages '(pt-BR)'` in the arguments changes
  the preferred languages for that run only. With no `appLanguage` saved and no `-lang`, with
  Portuguese first in the list, the app has to open in Portuguese.
- **The same text in English is longer and pushes the toolbar.** At the minimum window, "Run
  Tests ⌘↩" went to the overflow menu (`»`); in Portuguese it was the path "Construa sua pilha ›
  …". Check the minimum window in both languages, and when the middle column is narrow the path
  shows only the title, up to a width cap (`PathBar`). The toolbar keeps the width the item had:
  when the window grew again, the path came back cut off ("Cons… › 3 ·…"). The `.id` changes with
  the cap, so that the item is measured again. To see it, open at the minimum window and then
  without `-window 100x100`, or click the green button.
- **`\b` in Swift's Regex uses Unicode word boundaries, and `app.t(` has no boundary between the
  dot and the `t`** (as in "e.g"). The test that reads the `t("English", "Portuguese")` pairs from
  the code found zero pairs. Use an explicit class (`[.\s(]t\(`, in `ContentParityTests`).
- **`Regex` is not `Sendable`:** a global `let` with a regex does not compile in Swift 6 tests.
  Use a computed property.
- **The fixed text of the screens is not in Swift.** Challenges in `<lang>/challenges.json`, name
  and summary of the Network and HTTP Client scenarios in `<lang>/scenarios.json`, the paragraphs
  of the Overview, Challenges and HTTP Client in `<lang>/screens.json`, and the role of each piece
  on the stack map (`role`) and the chapter that explains it (`chapter`) in `checkpoint.json`. The
  deadline of each challenge is in both `challenges.json` files and `Challenge.verdict` uses it:
  `screenTextsMatchAcrossLanguages` requires the same number in both. A new scenario in `net.ts`
  needs text in one of the two files, otherwise `everyEngineScenarioHasItsText` fails. Swift keeps
  what depends on state (counters, verdicts, the "Challenge: " before the summary) and the
  interface labels.
- **The solution comes from `Resources/tcp/js/stack.ts`, which is a single one for both
  languages.** Comments inside a checkpoint come in `// en:` and `// pt:` pairs;
  `CheckpointBook.section` keeps only the line of the language. An untagged comment shows the same
  in both.
- **The readings draw Markdown tables**, with `|`. A `|` inside a cell breaks the row: write the
  calculation another way. The topic in "HTTP from scratch" that says otherwise is older than they
  are.
- **A figure's note is also a claim.** The text of `window-fills` said that, with the window
  notice, the longest silence dropped to 145 ms. The model gives 834: ana sends byte 2501 as a
  probe, web discards it because the queue is full, and the following 499 bytes wait behind that
  hole until the RTO. Linux escapes because its probe carries no new byte (it goes with seq
  `SND.UNA − 1`). Every number a chapter or a note quotes has a line in `ExchangeTests`,
  `RealModelTests` or `RealFigureTests`.
- **`isClosed()` is not `isFinished()`.** A sender that put the FIN in the first segment just
  because the stream was already closed, with bytes still to send, passed every `sender` test: in
  none of them did a closed stream need more than one segment. The test "FIN only after the last
  byte" closes before the first `push` and sends 2,500 bytes.
- **`x >>> 32` is `x >>> 0`.** Only the low 5 bits of the shift count, so the /0 route would compare
  the whole address. The `prefix-match` figure shows this, and `PrefixCheck` is checked against the
  engine.
- **A figure with `.animation(value:)` comes out mid-way in the screenshot** when the state changes
  in `onAppear`. With `\.figureStep` present, pass `nil` as the animation.
- **The cases of a picker do not show in the screenshot**, only the initial one. Change the value
  of the `@State`, take the shot and revert with `git checkout`. Shoot the last step too: only in it
  does the `time-wait` clock reach 60,042 ms, and it came out cut off at 388 pt.
- **A point's drag is measured on the chart, not on the point**, which moves along with the finger.
  `PlotArea` already names the coordinate space (`PlotScale.space`).
- **An extra piece goes into `Part.beyond`, not into the TCP book.** The "n of 6 pieces are yours",
  the progress bar and "Your stack is complete" count the whole book: three optional pieces in it
  would turn a finished course back into 6 of 9. `requiredPieces` is what counts, and
  `networkBooks` says which pieces run on the network. Without it, the network would announce as
  "Yours" a checksum nobody calls.
- **A frame waiting in the queue only becomes an event when it leaves it.** The screen animates
  from `send` to `arrive`: with the `send` at the time it entered the queue, 11 frames would cross
  the wan together, slower and slower. A discarded one records both events right away.
- **Repeating the loss with the same `inFlight` does not prove there was no second cut**, because
  halving gives the same number. The test "Later duplicates belong to the same loss" changes the
  value midway.

## HTTP from scratch

- **The HTTP pieces call each other by global name** (`RequestParser` uses `Headers` and
  `parseRequestLine`, `HTTPConnection` uses `RequestParser` and `ResponseWriter`). Exporting the
  student's piece is not enough: without `__useHTTP(mine)`, which reassigns those names in
  `http.ts` before the run, only the outermost piece would be theirs and the rest would still be
  the reference. The tests never call `__useHTTP`: there each piece runs in isolation, against the
  reference ones.
- **The course's `MarkdownText` draws neither tables nor numbered lists.** Only paragraphs, `## `,
  `- ` and code blocks. A table comparing TCP and UDP became a hand-aligned code block, and the
  numbered lists became bullets. The reading renderer is the same in the chapters and in the
  checkpoint readings.
- **`Headers` stores the name in lowercase**, so the response goes out with `content-length:` and
  the trailer with `x-content-length:`. It is valid (field names are case-insensitive), but a test
  that compares the trailer name with `X-Content-Length` fails. Compare in lowercase.
- **A string is one byte per character.** The Portuguese page has accents, so the server converts
  to UTF-8 (`utf8()` in `net.ts`) before measuring `Content-Length`. The client shows non-ASCII
  bytes as `\xC3\xA1` in the raw response, and the decoded body below.
- **A wrong answer that only changes the error message is not a wrong answer.** "Accepting data
  after the end" in `RequestParser` passed every test because the test of a body larger than
  `Content-Length` already throws the error. Before adding a variation to `WrongAnswerTests`, see
  whether it changes any observable behavior; if it does not, change the variation, not the test.
- **"Too many parts" in the request line needs a fourth part after the version.**
  `GET /a /b HTTP/1.1` already fails on the version (`/b`), so code that only looks at the first
  three parts passed. The test gained `GET / HTTP/1.1 extra`.
- **The HTTP Client did not notice an edited piece.** `NetworkLab` relaunches by `currentKey`, but
  `HTTPLab` only sent the request when there was nothing on screen: after editing a piece, the old
  exchange (from the reference) stayed there while "Who served it" already said "yours". `HTTPLab`
  keeps the pieces that generated the exchange (`sentFiles`) and resends on return when they have
  changed (`isStale`).
- **The relative number needs the whole connection in the key.** `net.ts` stored the ISN by
  `ip:port`, and in "Rush hour" the server serves several clients on the same port: each new
  connection replaced the others' ISN and the drawing showed seq and ack in the billions. The key
  has both ends, with direction.
- **A test that expects an error cannot accept any exception.** The `attempt` of the HTTP tests had
  an empty `catch`: a variable with the wrong name counted as rejecting the malformed request, the
  test passed and the message never showed up. The `catch` rethrows what `__tests.isMistake(e)`
  flags (what the engine throws for a mistake in the code), and the harness fails the step that
  called a piece the file does not define, even if the test swallows the error.
- **A saved result that does not say which code it came from goes stale silently.** The "won" badge
  of the Challenges stayed after the piece changed, and the sidebar counter with it. A win records
  the version of the pieces (`challengePieces`, a digest of the code); with another version it
  stops counting, and the screen runs the challenge again on opening.
- **The sender's "in flight" includes what has not gone out on the wire yet.** The SYN waits for
  ARP at the interface with the timer already running. `SenderTrace` counted only the frames sent
  and the screen said "nothing in flight" with the timer at 1,000 ms. `next` now also comes from
  the record's `inFlight`, and `unsent` says how much is still to go out.
- **A destination that does not answer is not a lost frame.** In the routing scenario r1 receives
  the SYN and no drop shows up. Before drawing the loss ×, look for the `drop` event; without it,
  write "no answer".
- **An infinite loop leaves no stack.** The Watchdog ends the context and there is no exception to
  read. `net.ts` records which student piece is running (`running`), and the deadline message names
  it.
- **The network challenges only use the TCP pieces.** `NetworkLab.mineInTCP` leaves the HTTP ones
  out: they showed up in the list and changed the digest that invalidates a win.
- **Autocomplete explains the ready-made pieces with the `// en:` and `// pt:` pairs.** A pair just
  above a method in `Resources/<course>/js` becomes its documentation, and shows up in the solution
  too. The other comments do not come out.
- **`"\r\n"` is a single `Character` in Swift.** Counting positions in a request with
  `for c in text` loses one byte per line, and the figure's cut lands in the wrong place. The HTTP
  figures walk `unicodeScalars` and count with `utf8.count`.
- **`(list, question() ? a : b)` copies the list before the question.** Swift evaluates the tuple
  left to right: the `BodyLength` path came out without the last question, with the right verdict.
  Call it first, store it in a constant, and test the whole path, not just its end.
- **Whoever pretends to be the server reads what is encrypted for it.** In the handshake with r1 in
  place of web, "encrypted" does not mean "r1 cannot see": the key was agreed with it.
  `Message.sealed` means "r1 does not have the key", and not "goes encrypted".
- **The Portuguese detector flags `é`, `ã` and the like in any English text**, even in "café" and
  "brûlée" in a UTF-8 example. In English texts, use another language with non-ASCII letters
  (`Grüße`).
- **Two requests in one chunk go through the `server` checkpoint with no error.** It closes after
  the first, and the leftover vanishes. This is stated in the `request` reading; the one that
  handles the leftover is `persistent`. A new test there would undo solved pieces.
- **A segment goes through a new frame on each link, and the repeat mark goes with it.** Counting
  frames with `retransmit` doubled the retransmissions in the Challenges.
  `Simulation.retransmissions` only counts the frame that left the card that has the datagram's
  source IP; do the same in any count made over `frames`.
- **A figure that does not fit widened the whole chapter.** A `fixedSize` on a row of labels, with
  the font at 150% in the minimum window, cut both ends off all the text. Now `FigureCard` shrinks
  the drawing's font until it fits, without going below 100%. `everyFigureFitsTheNarrowestColumn`
  measures it: the TCP ones fit at 150%, the other courses' at 100%. It only sees the first choice
  of each control: on a slider, the longest text goes in `widest`.
- **The RST comes before the ack.** In RFC 9293 (3.10.7.4) the order is seq, RST, SYN, ack, and an
  RST ends it there. CS 144 only marks the error and keeps sending with RST: the `sender` statement
  says where the two part ways. In SYN_SENT, giving up does not send an RST (3.10.5).
- **The test of a rejected value cannot have another reason to fail.** `Content-Length: 5abc` came
  with a body, and the error was the leftover one: code that read 5 passed. Now the rejection is
  also required before the body arrives.
- **With fewer than four segments in flight, the loss is a timeout.** There are not three left to
  repeat the ack. In the sawtooth, "lose one here" with the window at 1 said it "halves" and took
  it to 2.
- **A statement that does not say what keeps working lets through code that locks everything.**
  `setError` only raises the flag, and the queue keeps accepting and delivering bytes: the sentence
  went into the statement, and the test "Error flag" writes and reads after the error.
  `infiniteLoopTimesOutOneTestOnly` needs a test that never calls `pop`.
- **An empty `Content-Length` is an error, not zero.** `Number('')` is 0, and `parseInt` reads
  `5.0` and `5abc`. The tests require `''`, `0x5` and `5.0`, with no body following.
- **The course is called Networking, and its id is still `tcp`.** The id names the resources folder,
  the routes, the progress file and the published page. Only `CourseID.title` changed.
- **The order in which a ring slot changes is part of the contract.** A driver that gives the slot
  away before writing the buffer passes a test that only looks at the final state. The `ring` test
  records every change in a list.
- **A test of a refused packet needs one reason to refuse it.** An IPv4 header that was too short also
  failed the checksum, and code without the size check passed. The test now recomputes the sum.
- **A chapter's table cannot hold a `|` in a cell**, not even in code: the or operator goes in a list.
- **The first part is not the first required one.** Bits and Bytes comes first and is optional, so
  tests and screens that want "where the course starts" take the first part that is not optional.
