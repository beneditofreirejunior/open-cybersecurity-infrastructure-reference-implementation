# Release Process

Document describe how versions of the Open Cybersecurity Infrastructure Reference Implementation are released. Every release follows it, starting with version 1.0.0.

## Versions

The repository uses [Semantic Versioning](https://semver.org/). Each release has a tag in the form `vX.Y.Z`. Modules are used through this tag, so they follow the version of the repository.

Two pieces also have their own version number:

- Comparable Security Outcomes Measurement Method
- Third-Party Integration Baseline

Reports and checklists cite these numbers. A piece keeps its number until the piece itself changes. All numbers start at 1.0.0. The [changelog](CHANGELOG.md) of each release lists the version of each piece.

## What changes the version

Major version:

- Modules: variable or an output is removed or renamed, or a default changes in a way that breaks existing use.
- Measurement method: definition, formula, unit, or data source of an indicator changes.
- Third-Party Integration Baseline: condition is changed or removed.

Minor version: change that keeps existing use working, such as a new optional variable, a new indicator, or a new baseline condition. Reports cite the version of the baseline, so a result with a new condition can be told apart.

Patch version: correction that changes no interface and no result, such as a fix in a text or in a test.

## Release criteria

Release is made only when all of these are true:

1. All checks of the continuous integration pass on the release commit.
2. The changelog lists the changes under the new version, with the release date.
3. When the release changes the modules, they were validated again in the reference environment, from a published commit. The validation notes cite that commit. The code of the modules does not change between that commit and the release.
4. The status line of each released document names the released version. It no longer says draft or in development.
5. The citation file, `CITATION.cff`, has the new version and date.

## Steps

1. Update the changelog, the citation file, and the status lines in one commit.
2. Wait for all checks to pass on that commit.
3. Create a signed tag with `git tag -s vX.Y.Z -m "vX.Y.Z"` and push it.
4. Publish a release on GitHub from the tag, with the notes from the changelog.
5. Check that Zenodo archived the release and assigned a DOI to it.

## Who releases

Maintainer releases versions. Until the governance document described in the [roadmap](ROADMAP.md) is published, the maintainer is the original author.

## Corrections after a release

Published release is never changed. And the correction goes into a new release.
