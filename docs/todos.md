# Todos

## Release information

* [x] Release version 1.3.2 with the false/nil constant lookup fix.
  * Why: Users need a published gem containing the false/nil constant lookup fix, and the release should be verifiable on RubyGems.org.
  * Done when:
    * The gemspec and changelog identify version 1.3.2.
    * The gem builds successfully.
    * Version 1.3.2 is published on RubyGems.
    * RubyGems.org confirms version 1.3.2 as the latest version.

* [x] Reconcile the gemspec release metadata with the project changelog and published releases.
  * Why: The gemspec previously listed `2020-11-01`, while the changelog omitted published version 1.3.0. Inconsistent metadata made it difficult to tell what had actually been released and supported.
  * Done when:
    * The gemspec version and date, if retained, are checked against the published gem history.
    * The changelog accurately describes released versions.
    * Any unreleased changes are clearly labelled as unreleased.

## CI improvements

* [x] Add a gem build check to GitHub Actions.
  * Why: The workflow previously ran the test script without checking whether the gem could be packaged from the repository contents.
  * Done when:
    * CI successfully builds the gem from the checked-out source.
    * A packaging failure causes the workflow to fail.

* [x] Upgrade the GitHub Actions checkout action from its legacy major version.
  * Why: The workflow previously used `actions/checkout@v2`, an old major that risked incompatibility with current GitHub-hosted runners and missed upstream fixes.
  * Done when:
    * The workflow uses a supported `actions/checkout` major version.
    * Push and pull request runs complete successfully.

* [x] Test the built gem as an installed package in CI.
  * Why: The workflow builds the gem, but the test suite loads the library directly from `lib/`, so it would not catch a package that builds but cannot be installed or loaded correctly.
  * Done when:
    * CI installs the generated gem into an isolated gem home.
    * CI successfully requires and exercises the installed package.
    * The installed-package check runs separately from the source-tree test run.

* [x] Limit GitHub Actions to the permissions required by the test workflow.
  * Why: The workflow only checks out source, runs tests, and builds the gem, but the repository currently grants `GITHUB_TOKEN` write permissions by default and allows Actions to approve pull requests.
  * Done when:
    * The workflow explicitly grants only `contents: read`.
    * The repository default token permission is read-only.
    * Actions is not allowed to create or approve pull requests.
    * The workflow succeeds with these permissions.

* [x] Require successful CI checks before merging changes to `master`.
  * Why: There is no branch protection rule or ruleset, so pull requests can be merged even when the Ruby matrix fails.
  * Done when:
    * A rule targets `master`.
    * The rule requires pull requests and the Ruby matrix checks to pass before merging.
    * The bypass policy matches the repository's intended maintenance workflow.

## Security documentation

* [x] Clarify the security guarantees and limits of parsing untrusted Ruby strings.
  * Why: The repository description says parsing without `eval` makes the parser safe, but the array-based constants API uses `Object.const_get`, which follows Ruby's normal constant lookup behaviour and may invoke autoloading or `const_missing`; the parser also has no resource limits for hostile inputs.
  * Done when:
    * The repository description and README explain that source expressions are parsed rather than evaluated.
    * They describe side effects possible through Array-based constant lookup.
    * They avoid presenting the gem as a general sandbox.
    * They document input-size or trust assumptions.

## Ruby compatibility

* [x] Define the supported Ruby version range and align CI with it.
  * Why: The changelog says Ruby 2.6.6 or later is supported, but the CI matrix originally covered Ruby 3.0 through 3.4. Users need a clear minimum version, and CI should check both that minimum and a current Ruby version.
  * Done when:
    * Project documentation states the minimum supported Ruby version and the CI compatibility policy.
    * CI tests the declared minimum and the current Ruby version or versions the project chooses to support.

## Parser correctness

* [x] Treat explicitly supplied `false` and `nil` constants as present values.
  * Why: Constant lookup currently uses a truthiness check, so valid values can be mistaken for missing constants. This affects both top-level and nested constant lookup.
  * Done when:
    * Lookup distinguishes a missing key from a key whose value is `false` or `nil`.
    * Regression tests cover both values at the top level and in nested constants.

* [ ] Add an opt-in defined-only mode for Array-based constant lookup.
  * Why: The Array form currently uses `Object.const_get`, which follows Ruby's normal lookup behaviour and may autoload files or invoke `const_missing`. Some callers need to resolve already-defined constants without those lookup side effects, while existing callers must retain their current behaviour.
  * Design: Add an optional `constant_lookup:` keyword to `StaticLiteralParser.parse`. Its default, `:ruby`, exists to preserve existing Array lookup behaviour and is not a blanket recommendation for new calls. New callers should choose `:defined_only` when they need to avoid autoloading and `const_missing`, and choose `:ruby` when they need Ruby's normal lookup semantics. The `:defined_only` mode applies to Array constants only; Hash constants retain their explicit-map behaviour. For each `::`-separated path segment, check the current constant owner (a `Module` or `Class`) with `const_defined?(name, false)` and `autoload?(name, false)`. Reject missing or autoloaded constants, and retrieve only directly defined constants with `const_get(name, false)`. Do not intentionally call `const_missing` or trigger autoloading. Reject unknown modes with `ArgumentError`.
  * README examples: Show that omitting the keyword preserves current Ruby lookup, and show an Array-based call with `constant_lookup: :defined_only`. Include runnable examples for a defined constant and for missing or autoloaded constants being rejected, and explain the difference in behaviour.
  * Compatibility: Keep every existing two-argument call valid and preserve its results, errors, and lookup side effects. Do not change the default mode. Ship the feature as a minor release within the current major version; application code must not need changes to upgrade.
  * Steps:
    * [x] Compare the optional keyword with a separate method. Both designs preserve existing two-argument calls; use the keyword because lookup policy is an option on the same parse operation and a separate method would add a parallel entry point.
    * [x] Add regression tests in `test/static_literal_parser_test.rb` for existing calls without the keyword, including Array lookup behaviour and Hash-based explicit maps.
    * [x] Add tests for `:defined_only` resolving defined top-level and nested constants, rejecting missing and autoloaded constants, and not invoking `const_missing`; confirm Hash maps remain explicit and unknown modes are rejected.
    * [x] Implement the optional `constant_lookup:` keyword in `lib/static_literal_parser.rb`, preserving the `:ruby` default, applying `:defined_only` only to Array constants, and raising `ArgumentError` for unknown modes.
    * [x] Add runnable examples to `README.md` showing the default mode, the opt-in mode, and how missing or autoloaded constants are handled.
    * [x] Clarify in `README.md` that `:ruby` is the compatibility default, and recommend each mode according to the lookup semantics new callers need.
    * [ ] Run the test suite on the declared minimum and current Ruby versions, and build the gem successfully.
    * [ ] Prepare the minor release by updating the version and changelog in `static_literal_parser.gemspec` and `README.md`.
    * [ ] Publish the release and verify RubyGems.org lists it as the latest version.
  * Done when:
    * Every implementation, documentation, and release step above is complete.
    * The published minor release is visible as the latest version on RubyGems.org.

