---
name: commit-ai-spec
description: Write a commit with latest changes including ai-spec
allowed-tools: Bash, Read, Write
---

Let's commit the latest implemented feature (from the current Agent session) and ai-spec for future reference.
Commit message should be concise and a summary of what was included (check the ai-spec file for more details).
Try to make commits cohesive and if it is required make more than one commit.
Make sure the ai-spec files gets checked-in and the commit message should be prefixed with '[ai]'
Before commiting, update the `INDEX.md` file in the `ai-specs` to include the new entries.
DO NOT EVER ammend a commit
