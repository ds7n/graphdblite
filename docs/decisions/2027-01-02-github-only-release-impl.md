# 2027-01-02: release scripts and guide are GitHub-only

GitHub is the main host. Forgejo is a mirror that copies from it, so nothing is published or pushed there.

## Delete `scripts/publish-release.sh`
- Decision: remove the script instead of making GitHub its default.
- Alternatives: keep only its `--github` half.
- Why: `dev-build.yml` creates both the tagged release and `dev-latest` with more targets than a local build has. A manual upload for the same tag would collide with it. The guide kept the script for Forgejo only.

## Keep `--github` as an accepted no-op in `populate-go-libs.sh`
- Decision: GitHub is the only source, and the old flag still parses. `--forgejo` is now an unknown argument.
- Alternatives: drop the flag and change `release-go.yml`.
- Why: that workflow checks out the released tag and runs the script from it. Scripts in older tags need the flag.

## `populate-go-libs.sh` no longer reads `.env`
- Decision: overrides come from the environment only.
- Why: `.env` was read for the Forgejo address and owner. Nothing else needs it.

## Correct the tag in the script's "Next steps"
- Decision: print `bindings/go/vX.Y.Z` instead of `vX.Y.Z-go`.
- Why: Go does not recognize the old form for a module in a subdirectory (see `release-go.yml`).

## Leave two comments in the workflows
- Decision: `python-wheels.yml` and `release-go.yml` each still mention Forgejo in a comment.
- Why: workflow files need the owner's approval, and comments alone are not worth a stop. Correct them with the next real change to those files.
