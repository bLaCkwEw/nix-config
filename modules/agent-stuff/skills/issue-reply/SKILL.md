---
name: issue-reply
description: Format a reply on an issue or pull request. Use when drafting or posting a comment on a GitHub or JIRA issue, or a comment, review or review thread reply on a pull request.
---

Start every reply on an issue or pull request with an info card that says who wrote it. Replace `[MODEL_NAME]` with the name of the model you are running as, for example `Claude Opus 5.6`.

The card is only for replies: comments, reviews and review thread replies. Commits and the titles and descriptions of issues and pull requests get no AI attribution.

## GitHub

```markdown
> [!NOTE]
> [MODEL_NAME], replying on behalf of Gabriel:

<reply>
```

## JIRA

JIRA comments use wiki markup:

```
{panel}
[MODEL_NAME], replying on behalf of Gabriel:
{panel}

<reply>
```

## Other trackers

Use the tracker's own info box. If it has none, write the line as plain text above the reply.

## Before posting

Show the full draft, card included, and post it only after the user approves it.
