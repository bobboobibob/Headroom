# Contributing to Headroom

Use an Apple silicon Mac, Xcode 26 or later and XcodeGen. Run `./script/build_and_run.sh --verify` from the repository root to build and open the app. Local builds use an ad-hoc signature. For development signing, copy `LocalSigning.xcconfig.example` to `LocalSigning.xcconfig` and supply your team ID.

`Packages/HeadroomCore` owns provider identities, quota models, credential storage and parsing. `App/Sources/Services` coordinates refreshes. Panel, menu bar and settings views live under `App/Sources`.

For a new provider, identify the supported account or usage interface first. Register the provider in the core catalog, implement its usage reader and map its windows into the menu bar and panel. Make access opt-in, handle expired credentials and missing data, and add a parser test with synthetic fixtures. Keep tokens and cookies out of logs, issues and test files.

Run `swift test --package-path Packages/HeadroomCore -j 2` before submitting a pull request. For UI changes, check both appearances on macOS and describe what you verified.
