# Dimension Shift: Reflection on using LLMs

## Which LLMs and agents, and for what

I used one model family for the whole project: **Claude** (Anthropic), mostly **Claude Opus**
working as a coding agent through Claude Code in the Claude app. The agent cloned the repo, ran
Godot 4.7 headless in its own Linux workspace, ran the tests, committed and pushed, and copied the
finished files to my PC through the app's link to my computer. Every commit it made ends with a
`Co-Authored-By: Claude` line, and every prompt I gave it is in [`Prompts.txt`](../Prompts.txt).

| Stage | What I did | What the LLM did |
|---|---|---|
| **Requirements** | Wrote the idea, three design documents (mechanics, art, Character Customizer sketches) and every feature request; decided what to keep or drop | Turned short asks into concrete behaviour and named the decisions it made in each commit message; flagged gaps (e.g. what "camera between player and wall" means in practice) |
| **Architecture** | Chose the engine and platform after reading its options | Drafted the Project 3.0a architecture posting: Godot vs Unity/Unreal, desktop vs web vs mobile, JSON levels vs a database, with trade-offs |
| **Code** | None written by hand. I directed the work and reviewed it by playing | Wrote all the GDScript, shaders, the level JSON (from Python generator helpers), the installer scripts and the sound synthesiser |
| **Testing** | Play-tested after every push, collected classmate feedback | Wrote 13 headless test suites, including a bot that plays all 30 levels; rendered screenshots and looked at them before visual commits; profiled the game loop |
| **Documentation** | Asked for the docs and checked them against the game | Wrote the README, `INSTALL.txt`, commit messages, the Project 3.x write-ups, the video script and these final documents |

## What worked

- **Clear asks with a reference got close to right first time.** The mechanics document
  (7 features, each a paragraph) came back as 8 commits, one per feature plus a bug it found on the way, each with tests.
  The Character Customizer sketches got the Store and Locker I drew, card layout and all.
- **"Name every design decision" in the project instructions.** Because every commit message lists
  its decisions, I could see where it had filled a gap and push back. For example, it chose three
  key slots per action instead of two so no default binding was lost, and spike deaths restart the
  level the same way squishing does.
- **The level bot.** Thirty levels with a dozen interacting mechanics would have been impossible to
  re-check by hand after every physics change. `levels_test.gd` caught level layouts broken by
  later mechanic changes many times before I ever saw them.
- **Small commits.** One task per commit (75+ commits) made it easy to find which change broke
  something, and the history reads as the story of the project.
- **It raised problems I hadn't thought of:** it replaced the Mario, Batman, Spider-Man,
  Superman and Majora's Mask items I asked for with original ones because they're other companies'
  characters, and it generated original music instead of downloading "free" music whose licence
  could be wrong.

## Where it was wrong, and how I found out

| What it got wrong | How it was found | Lesson |
|---|---|---|
| **Level 21 was impossible for a person**, but its own test passed. The bot jumps on the exact best frame, so it cleared a ledge that a human can't with a double jump. | I played it (2 Dec). | A test written by the same agent that wrote the code isn't verification. The fix added a physics check with human timing to the test ([bcf8cc4](https://github.com/MaxBrickman06/Dimension-Shift-Project-3-/commit/bcf8cc4)). |
| **Mid-air unflattening put you back at the old depth**, dropping you into the void in level 10. Every test started from standing on a platform. | A classmate's playtest (18 Nov). | Edge cases come from real players; each fix got a regression test. |
| **The goal could be collected through a round wall**, because "touching" used straight-line distance. | I found it playing (6 Nov). | It had applied the 2D rules to the curved view without thinking about the far side. |
| **Installed copies had no sound.** It published the downloads on 25 Nov before adding sound in the same session, and its tests ran on the source, not on the installer. | I installed from the `INSTALL` branch (1 Dec). | Test what users actually get. It now rebuilds and checks the zips after every change. |
| **Its first test bot released jump one frame early**, halving double jumps, so new levels looked unsolvable. | It traced the failures to the bot, not the levels (6 Nov). | Check the test before changing the code to fit it. |
| **It sometimes decided instead of asking.** It put the round-wall camera outside the wall (Mario Odyssey style) when I asked for it between me and the wall, and combined the editor's add buttons into one menu. | Commit messages (it named both). | Mostly good calls, but I wanted to be asked about things I'd specified. I accepted both. |
| **It misread a write-up request (Project 3.2)** and started building a progress-tracking feature with level locking. | I stopped it partway. | It acts on its best guess; I learned to say "don't change code" when I only want writing. |
| **It worked on a cloud copy** at first, so I didn't see changes on my PC, and my local folder wasn't a git clone. | I couldn't find the new features locally (5 Nov). | Added a standing instruction to keep my local copy in sync after every change. |
| **The architecture plan promised more than was built**: a web build on itch.io and CI with GitHub Actions. | Comparing the plan with the final repo. | Plans from an LLM read as confident commitments; I marked them dropped/partly done in the requirements. |

## What I would do differently

1. **Write acceptance criteria before asking for a feature.** "Level 21 is possible" meant
   "possible for a person with normal timing", but I never wrote that down, so the agent tested
   the wrong thing. Lecture 4's Given/When/Then would have caught it.
2. **Get someone else to play earlier.** The classmate found three real bugs in one session after
   a month of only me and the bot testing. I'd ask for playtesters every week, not once.
3. **Set up CI and an `AGENTS.md`/`CLAUDE.md` from day one**, so the build, test commands and my
   rules ("one commit per task", "keep my local copy in sync") live in the repo instead of in chat
   instructions I kept adding to.
4. **Clone the repo locally from the start** instead of a plain folder copy, so syncing is a `git pull`.
5. **Review diffs, not just the game.** I reviewed by playing, which catches behaviour but not code
   quality. With about 9,500 lines of game code I never read line by line, I'm trusting the agent's structure more than I'd like.
