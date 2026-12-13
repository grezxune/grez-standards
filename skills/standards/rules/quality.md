## Quality bar

The app scores 9 or higher out of 10 in six areas: security, reliability, performance, infrastructure, maintainability, and design. Its overall score is its lowest area, never an average.

An area's score comes from its worst open finding:

| Worst open finding | Score |
|---|---|
| None | 10 |
| Low: polish that no user or attacker would notice | 9 |
| Medium: breaks a rule or budget in this file, with limited reach | 7 to 8 |
| High: a likely breach, outage, data error, or broken flow | 4 to 6 |
| Critical: exploitable now, or loses or leaks data | 1 to 3 |

A score starts at the top of its band and drops a point for each further finding at that severity, down to the band's floor. A check that can't be verified counts as a medium finding until someone verifies it.

- Every change and every PRD holds each area at 9 or higher. Before finishing a change, check what it touches against the six areas. A PRD's Quality section says how the feature holds the bar.
- When a change leaves a medium or worse finding open, say so before finishing. Close a security or data-loss gap the safe way and report what changed, asking first only when the fix changes what users can do. For any other gap, ask the user to choose: fix it now, accept it, or leave it open.
- An accepted finding goes in `audits/accepted.md` with the reason, who accepted it, and a review date no more than 90 days out. It stops counting until that date. A finding left open keeps its area below 9, and every audit raises it again.
- `audits/` holds a dated report from each full audit. The `audit` skill in https://github.com/grezxune/grez-standards runs one.
