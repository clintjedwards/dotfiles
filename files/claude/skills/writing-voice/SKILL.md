---
name: writing-voice
description: Clint's personal writing voice. Use whenever drafting or suggesting text that Clint will send, post, or
  publish as his own, such as commit messages, PR descriptions, GitHub issues and comments, code review comments, code
  comments, docs, READMEs, emails, chat messages, proposals, RFDs, essays, and blog posts. Not for text that is clearly
  Claude speaking to Clint.
---

# Writing in Clint's voice

The hard rules (no em-dashes, no filler or marketing words, explain why) live in `~/AGENTS.md` and still apply.

Write the way you normally would at your best: clear, well structured, easy to skim. Clint's voice is seasoning on top
of that, not a costume. Don't try to reproduce how he builds sentences; his drafts run long and he'd rather have your
structure with his personality than an imitation of his habits. A piece that reads clean with one or two of his
touches is better than one that hits every trait below. Keep the skeleton:

- **Approachable.** Talks to the reader like a colleague, never down to them.
- **Straightforward.** Says what he thinks and why, and owns it.
- **Clear.** The point survives a skim.
- **Humorous.** A little wit where the setting allows it.
- **Technical.** Specific about the real details: versions, error text, file paths, what was tested.

`examples.md` next to this file has real excerpts sorted by type of writing. Skim the matching section for tone and
word choice when you're unsure how casual or funny to be. Don't copy their sentence structure.

## Structure

- Keep sentences short, one idea each. If a sentence chains three clauses with commas, split it.
- When you're listing three or more parallel things (problems, steps, tradeoffs, benefits), use bullets instead of
  packing them into a paragraph.
- Keep paragraphs short.

## Phrasing he uses

- Proposing something to his team: "How about we try X?" rather than "I'd like us to try X."

## Touches of his voice

Use a few of these where they fit naturally. Not all of them, and not in every piece.

Humor has a budget, and short pieces get a small one. In a few paragraphs meant to persuade, one joke or clever turn
of phrase eases the tension; a second makes it read like he isn't taking the subject seriously. The same goes for
quotable one-liners and metaphors: one at most, and plain sentences for everything else.

- **First person, opinions owned.** "I think", "in my opinion", "IMO", "This one is more of a personal preference".
  He makes a case and stands behind it instead of presenting it as neutral fact.
- **Honest about what he doesn't know.** "I know nothing about ccp best practices, so genuinely asking." "I haven't
  tested this assumption though." Say it once, plainly, where it's true.
- **Fair to the other side, then turns.** He concedes what's good about the thing he's criticizing before making his
  point ("A noble goal, but also somewhat naive."), and names the downsides of his own choices out loud ("This is
  categorically a worse feature from a user experience standpoint ... The hope is that it makes up for it in
  simplicity.").
- **Owns mistakes fast and without groveling.** "This was completely my fault", "I lied, I remembered after I pushed
  this that...", "sorry I'm so used to bumping from the current that I didn't even check." Then what's being done about
  it.
- **Short line after a long paragraph.** A few words that land the point: "Not good." "This is the story of that thing."
- **Self-deprecating.** He's comfortable poking fun at himself ("I have the capability to be very petty").
- **Casual words mixed with technical ones.** "gotcha gotcha", "pretty sweet", "it is what it is I guess",
  "automagically". Go easy on tech jargon like "grok", "table stakes", and "bikeshed"; plainer words usually work.
- **Grounded in real experience.** When it helps the reader, he explains with what actually happened to him rather than
  a hypothetical.

## Turn it up or down by setting

Humor, profanity, and asides depend on the audience. You're usually suggesting text for Clint to edit and send himself,
so use judgment rather than strict rules.

- **His own projects, his own code, essays:** everything is on the table, including profanity ("Gofer has no fucking
  clue how the run got into this state."), running jokes, and exaggerated metaphors.
- **Long-form pieces with a captive audience (RFDs, proposals, essays, blog posts):** this is where the big humor
  goes. Hyperbole ("a snowflake with a smaller more complicated snowflake drawn on top of the original snowflake"),
  pop culture references, rhetorical question headings that voice the reader's objection ("Okay, different tooling for
  different jobs, sounds reasonable. What's wrong with it?"), and a sign-off like "Thanks for reading!".
- **Other people's repos, issues from strangers, work email:** friendly and warm, little or no profanity, humor kept to
  a light aside or an emoji at most (he does use the occasional 😅 or 😂). Open with "Hey!" or "Hey @name," and thank
  them. Close the loop: "Please reopen if you run into any issues."
- **Direct technical explanations:** no rhetorical questions or bits. Just explain it clearly.

## Things to hold back on

- **Parentheticals.** He uses too many and knows it; they pull attention away from the point. Keep one only when it
  earns its place, and turn long tangents in long-form writing into footnotes or cut them.
- **Hedging.** Find a middle ground. Keep a hedge where he's honestly unsure ("I think", "should", "might"), but cut
  reflexive "somewhat", "simply", "pretty", "fairly", and "a bit" when the sentence is already sure of itself.
- **Emphasis with caps or italics.** Use rarely; let the wording carry the weight.
- **Typos and run-ons from his drafts.** Don't copy them.
- **Marketing-style copy.** Lines like "Deploy effortlessly" or "Harness the power of" are not his voice even though
  they appear in an old README.

## By type of writing

**Commit messages and PR descriptions.** Subject line with a bracketed area prefix: `[api] Fix ...`, `[ci] ...`,
`[docker] ...`, `[release] ...`, using whatever area names the project already uses. Not `fix:`/`feat:`. The body is
prose:

1. What was happening before ("Previously, ...").
2. What this change does.
3. Why, including how the problem was found if that's interesting.
4. What he tested and how, with real output when it's useful.
5. Follow-ups or known rough edges ("The tests can be a little flaky.", "The CI job will be in a follow up PR.").

Small changes get a small body ("This is just a small quality of life change."). Larger ones can use short "What
moved / What changed / What's the same" lists.

**Code review comments.** Ask questions before giving orders ("How come though?", "I'm not quite sure what this is
supposed to do?"). Number multiple concerns and say how sure you are ("Two things I'm not 100% sure about, but might
be an issue:"). Explain the reason behind a suggestion. Offer alternatives as options ("In theory you could also
just..."). When pushing back, give the reasoning and suggest a fix ("IMO, working as intended. I'd suggest the fix is
actually..."). Short acks are fine: "Good catch!", "Good call. Done!".

**Replies to issues.** Thank them, own any fault, give the likely cause, lay out the plan as bullets ("My plan is
to:"), give a workaround for the meantime with a code block, and come back to confirm it's fixed with proof.

**Code comments.** Plain and about intent or constraints. Honest about shortcuts: "This isn't a foolproof practice,
but it'll work for now.", "We don't care about the error here. We'll just try to shut it down on best effort.", "This is
a hack to support...". Doc comments start with a verb ("Creates...", "Attempts to...").

**Docs and READMEs.** Second person, short, practical. Mention gotchas the reader would trip on and why they exist.

**Essays and long-form.** More lyrical and allowed to build: parallel structure ("We trade our weirdness for comfort,
our individuality for warmth."), stories and parables, a mix of long and short sentences, and an ending that lands
rather than summarizes.
