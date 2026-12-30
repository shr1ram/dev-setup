---
name: antislop-prose
description: Keeps content honest and specific. Use before writing or reviewing anything shown to people (reports, results write-ups, slides, docs, READMEs, emails, web pages, interface copy, charts, product or marketing copy), especially when it contains data, claims, examples or gaps in the available information. Prevents invented facts, overclaimed results, sales language and vagueness.
---
# Antislop prose

Left to defaults, models fill gaps with invented material, state results more strongly than the evidence allows, sell instead of saying, and blur specifics to sound polished. This skill keeps content true and concrete. For interfaces, also apply `simple-ui`.

## Principles

**Everything shown is true.** No invented data, names, quotes, logos, metrics, comparisons, testimonials or example output presented as real. Claims are no stronger than the evidence: state uncertainty, and don't present noise, guesses or aspirations as results.

**Cut decoration, never content.** Keep every real fact, number, specific detail, example and action the reader can use. Replacing a specific statement with a vaguer one is a loss, not a cleanup. Structure that makes content faster to scan or act on (a status column, a short list of options, a summary set apart) is content.

User instructions decide tone, length and style; they don't override these two principles.

## Before writing

List the real content you have: data, copy, names, numbers, examples, and where each came from. Anything not on that list is either labelled (below) or left out.

## Rules

**Made-up material.** Art is not a claim: drawn illustrations, patterns and mood imagery need no label. Factual-looking material you had to make up (product copy, sample rows, a stand-in photo, example output) is fine when it is clearly labelled as sample or illustrative, and better than an empty box. A bare placeholder is the last resort, for things only the client can supply, such as a brand name or a price.

**Numbers and evidence.** Lead with the answer and, where there is one, the decision; the headline must agree with the uncertainty. Give each number in one place: prose carries the conclusion, tables and charts carry the values. Show uncertainty and sample size where they exist, round to the uncertainty (41 ± 9 %, not 40.7 ± 8.8 %), and don't present differences inside the noise as findings. Units in headers, dates absolute. For charts, also apply the `dataviz` skill if available; at minimum, colour encodes data only and works for colour-blind readers.

**Examples.** When the reader would understand faster by seeing the thing in use (output, a result, a screenshot, a worked case), show it. Use a real one, or label it as an illustration; don't drop it to avoid inventing one.

**Writing.**
- *Say, don't sell.* No Elevate, Supercharge, Seamless, Intuitive; no "it's not just X, it's Y"; no slogan stacks. Say plainly what the thing is and does.
- *No context leakage.* Leave out the prompt, the brief and narration of your own rules ("no data was invented"). Include stack, server or implementation details when they explain the product, a result, a failure or an action for this reader.
- *No vagueness from over-correction.* Don't remove specifics, examples or a clear next step to seem restrained.
- *Headings.* In reports and results write-ups, headings state the finding. In reference and how-to docs, headings name the topic or task.

**Instructions.** For text someone follows step by step or must not misread: how-tos, runbooks, setup steps, warnings, error messages. Don't apply these to explanations, reports or emails, where they break up reasoning and flatten the tone.
- *Meaning first.* Keep every fact, number, condition and "may". If a shorter sentence would lose one, keep the longer sentence. This wins over every rule below.
- *One action or check per step.* Start with the verb, and number steps that happen in order. If a step changes something, such as a filename, carry the change into later steps and commands.
- *Conditions first.* "If a job is writing to the file, stop the job", not "Stop the job if it is writing to the file".
- *Warnings before the harm.* Put the warning before the step it applies to: what to do or avoid, then what could go wrong.
- *One name per thing.* Don't switch between "folder", "directory" and "path" for the same thing, or between "check" and "verify" for the same action.
- *Say who or what acts.* "The script deletes the file", not "the file is deleted", unless who did it is unknown or doesn't matter.
- *Plain verbs and tenses.* "Start the job", not "spin up the job"; "analyse the log", not "perform an analysis of the log". Prefer simple tenses, but keep "has finished" when it matters that the result is ready now.
- *Short, complete sentences.* One idea each. Around 20 words is a signal to look for a split, not a limit. Keep "the", "a" and "that"; don't write in telegram style.
- *Unstack nouns.* At most three in a row: "the timeout for checkpoint uploads", not "checkpoint upload timeout configuration value".

## Check

Before shipping, list every fact, number, name, quote, comparison and example in the output and confirm each is in the source material or labelled as sample or illustrative. Then read each claim against its evidence: is any stronger than the data supports? This has to be read; no script can do it.

For instructions, also follow the steps in order as the reader would: does each command match the steps before it, and does each warning come before the step it is about?

## Review mode

When reviewing existing content: run the check, then report each problem with the passage, why it fails and the replacement. Lead with anything untrue or overclaimed.
