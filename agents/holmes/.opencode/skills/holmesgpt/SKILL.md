---
name: holmesgpt
description: Investigate or change anything in the Kubernetes cluster through HolmesGPT, which runs inside it. Use it for every question about the cluster, its apps, databases, alerts or metrics, since you have no direct access.
---

Ask HolmesGPT with `./holmes-chat.sh "<question>"`. Pass the user's question with any context they gave; don't narrow it down with your own guesses.

- Follow-up questions continue the same conversation, so HolmesGPT keeps what it already found. For an unrelated problem, start over with `./holmes-chat.sh --new "<question>"`.
- An investigation can take a few minutes. Wait for it.
- Report what HolmesGPT found and say it came from HolmesGPT. Don't add causes or fixes it didn't find.
- If the reply lists a change waiting for approval, show the user the exact command and ask. Run `./holmes-chat.sh --approve <id>` only after the user says yes, and `./holmes-chat.sh --deny <id> "<reason>"` otherwise.
