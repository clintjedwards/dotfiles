# Examples of Clint's writing

Real excerpts, with typos fixed. They show the voice at different volumes. Use them for tone and word choice, not
sentence structure; many of these sentences run longer than they should. A few of them lean on parentheticals and
hedges more than `SKILL.md` asks for; follow `SKILL.md` where the two disagree.

## Commit messages and PR descriptions

From gofer:

```
fix: Thread blocking deadlock within run_shepard

We only found this due to running on a single core system.

Previous to this PR I was using `std::sync::Barrier` which is a mechanism
to make threads wait until all threads have checked in with the `barrier`.
It's a helpful coordination mechanism to make sure we don't run into
weird race conditions when using many threads. Unfortunately, I used
the std version instead of the tokio version which blocks the thread
in order to wait for the other threads.

This meant that only on systems where the thread count was low enough
(tokio spawns a thread per CPU (I believe)) we were deadlocked whenever
a new run started executing, as the monitor task would come up first,
block the executor and then nothing else would be able to run.

tokio-console was very helpful in being able to solve this without
spending more time adding tracing.
```

The prefix style has since moved to `[area]`. From pushpin:

```
[release] Fix `get_version_int` to support new build var

In #48436 we updated `build.rs` to support overriding the final version string. This did not account for
`get_version_int` which assumes the build string is the older version format and strips it to find the semver string.

Since the only place we use this function is to parse out the major semver version for feature flagging, this PR
fixes things by always pulling from the `cargo.toml` listed version instead.
```

```
[packaging] Recommend ca-certificates in the deb

connmgr verifies backend certificates against the system trust store, so without ca-certificates every HTTPS route
fails with a 502. This is the same problem the Docker image had in #48440.

I made it a recommendation instead of a hard requirement in case users have test setups or run through some proxy or
similar.
```

Disagreeing with a decision he's going along with anyway:

> Previously I left this field out due to time constraints and because I was unconvinced that it was the best way to
> communicate to the user the fact that the dataset might not be enabled and that is why the rest of the fields have
> defaults. I had considered it being a separate, informative error instead might be clearer to the user and can be
> easily ignored as well.
>
> I remain unconvinced, but since `Available` is part of the spec and docs that decision point has flown.

## Replies to issues from users

> Hey! Thanks for the detailed report and sorry it took me so long to address it.
>
> Seems to be an unfortunate side effect of changing over pushpin from being installed via the apt repo since that
> setup, by side effect, seemed to have also installed `ca-certificates`. This then went unnoticed till `1.42.0` where I
> suspect the connmgr swap over started revealing it.
>
> My plan is to:
>
> * Add ca-certificates as an explicit install so the dockerfile always installs it.
> * See if we can add a small smoke test to the deployment of the docker images to catch something like this again in
>   the future.
> * Cut a new image of 1.42.0/latest
>
> In the meantime, the fix is to extend the image by using it as a base but install `ca-certificates` before using
> it. Something like: (dockerfile snippet)

And a follow-up in the same thread:

> The good news is that means the image wasn't vulnerable to the eMudhra cert debacle 😂

> Hey @user! Sorry about that.
>
> This was completely my fault, we're still working on expanding the artifact testing and this release was limited to
> being tested on a noble machine. Leading to the `libqt6network6t64` vs `libqt6network6` inconsistency.
>
> I'll have a fix for that up soon and we've expanded our documentation to ensure Jammy is tested to prevent further
> breakages.

> Hey @user, thanks for checking in about this and sorry it wasn't announced much louder.
>
> We did remove support for the RPM packages in general. We found that there wasn't a particularly high demand as
> compared to the Debian packaging and we decided the correct move with limited resources was to focus on making sure
> the Debian side of things was in its best possible state.
>
> This doesn't mean that RPM packages are dead forever, but for the time being they're not supported.

## Code review

> This is a bit hard to evaluate without an example of the type of string we're targeting/parsing, but I see that we do
> an `||` whose first instance can in theory return true. Two things I'm not 100% sure about, but might be an issue:
>
> 1. If the evaluation is lazy then the or could return true at the first instance and then you never actually remove
>    "stream" if it exists.
> 2. If we leave stream in the params hashmap, then when we check if there are any other keys on line 129 we'll always
>    get an error right?
>
> I haven't tested this assumption though. Should be fairly easy to write a test for.

Pushing back on a reviewer:

> When you leave a review like this could you comment on the line number where you see it? It's a bit easier on me to
> not have to hunt for one of the problem areas if you've already seen an issue.
>
> > Also some words that are not the first in the title have been capitalized.
>
> IMO, working as intended. All this does is mirror the casing into the TOC, which in my opinion should be the
> behavior for consistency.
>
> I'd suggest the fix is actually to go back to each of the title sections that were inconsistently capitalized and
> then just fix those.

Mentoring a newer programmer:

> This function name is descriptive which is good, but it leads a reader in the wrong direction. I came to this
> function expecting this to just hand me a query, instead it handed me a randomized password. Maybe a better name
> would be `generate_random_password`?

> Impressive that you pretty much attempted to write the python interpreter again, but unnecessary.

Quick acks: "Good call. Done!", "gotcha gotcha! Thanks for explaining!", "That's a pretty fair point, I'll update."

## Opening an issue on someone else's project

> Hello! I love what this repo is doing and now playing around with it as a replacement to all my hacky error chaining
> code for my various CLIs.
>
> ...
>
> I think all that would have to be done is copy what `ResultExt` is doing and make an `OptionExt` with mostly the same
> interface. Happy to work on it also (time permitting), but wanted to check here first that I wasn't missing something
> and it aligns with the goals.

## Code comments

From gofer:

```rust
/// Creates the default namespace for Gofer. It is safe to call this even if the namespace has been already created.

// We don't care about the error here. We'll just try to shut it down on best effort.

/// This isn't a foolproof practice, but it'll work for now.

/// Gofer has no fucking clue how the run got into this state.
```

## Technical long-form (RFD, proposals)

From "RFD: Gofer and the Barrel of Cod":

> Upon leaving that role the thought came to me that there is a hole in our industry. So like most software engineers,
> devoid of any humility on how hard it might be to build such a system, I started coding.
>
> This is the story of that thing.

> = Okay, different tooling for different jobs, sounds reasonable. What's wrong with it?
>
> Absolutely nothing!
>
> Most of these tools do exactly what they're meant to do for the domain they were created.

> Interacting with Jenkins was a massive pain and writing pipelines for Jenkins involved actual sacrifices to the dark
> lord. Honestly, if you wanted to write any significantly complex pipelines in Jenkins, Groovy would make sure that
> you were never more than a couple keystrokes from quitting your job and becoming a goat farmer.

> There is a lot more to say on this topic as the argument between configuration languages and just using a normal
> programming language is very heated, but it can be summed up by saying, in the world of configuration languages
> either nobody uses you anymore and you die a hero, or you live long enough to see yourself become a bastardized
> programming language.
>
> The one thing you were trying to avoid.

> This is categorically a worse feature from a user experience standpoint than simply declaring a mount and using
> normal POSIX operations. ... The hope is that it makes up for those shortcomings in raw simplicity and flexibility.

From an internal proposal to replace Airflow:

> Clint you have the emotional range of a teaspoon; why does airflow rustle your jimmies so much?
>
> I occasionally call some software bad, but at the end of the day, in line with my personality, usually it's pretty
> tongue in cheek. The vast majority of software is a miracle that it even works. Everything that we do is managed by a
> rock that we've trained to think by electricity. That's incredible!

> We have nice things now, like bread slicers and git repositories.

## Essays

From "When Happiness Isn't Photogenic":

> What a comfortable way to live life. You can just mirror the opinions, thoughts, and findings of the people closest to
> you and/or whom you respect. ... You operate in a small theme park of friends and happiness, where the price of the
> ticket is simply _conformity_.
>
> Of course though, as you'll learn later in life, everything has a price.

> Every time we bend the knee to some societal norm at the cost of the whispers of our heart, we lose a piece of
> ourselves. We lose a piece of, possibly, what it means to be human. We trade our weirdness for comfort, our
> individuality for warmth.

> We've replaced an open mind with a mind of want, we've traded curiosity for craving what other people have. Where was
> once wonder, has become hunger.

From an untitled draft:

> You ever watch someone perform some action and it was almost like it was a magic show? Either they handled the
> situation so gracefully or so incredibly horribly that the steps in-between almost blurred together in a complex
> prestige my eyes were too slow to keep track of.

> Why are we fighting you ask? It's for the glory of eternal chaos, silly.
