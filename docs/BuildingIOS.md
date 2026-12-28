# Building Jasper for iPhone

The workflow in `.github/workflows/ios.yml` builds Jasper on GitHub's Intel macOS runner using Xcode, Haxe 4.3.7, Lime 8.1.2, OpenFL 9.3.3 and hxcpp 4.3.2. It does not change the engine's version number.

## Start a build

Commit the workflow, `tools/ios`, `Project.xml`, and the current source/assets to the GitHub repository. The Android/mobile source fixes in this checkout are required too; copying only the workflow into an older checkout is insufficient.

- Push the current project to a branch whose name starts with `ios-build/`, for example `ios-build/device-ipa`, to trigger the isolated iOS job.
- Once the workflow is on the default branch, it can also be started from **Actions → Jasper iOS IPA → Run workflow**.

The connection needs permission to update the repository and workflows. A read-only GitHub connection cannot upload or start this build. No Apple signing secrets are required for this unsigned job.

If compilation succeeds, download the **jasper-team-ios-unsigned** artifact from the workflow run. It contains `JasperEngine-jasper-team-unsigned.ipa`, build metadata and an unsigned-build notice. A failed compile produces logs instead of a substitute IPA.

## Signing

`jasper-team` is a display label, not an Apple signing identity. The workflow deliberately outputs an unsigned IPA. It cannot be installed with YimousIOS until it has been signed with an Apple-authorized certificate and a provisioning profile that covers the phone.

Certificate/profile management is available through an Apple Developer Program account. For personal testing without manually managing those files, AltStore Classic can handle Apple Account signing on Windows. Free-account apps need periodic renewal. Enter account credentials only in the signing tool's own interface; do not commit keys, certificates or profiles to this repository.

See [Apple's certificate guidance](https://developer.apple.com/help/account/certificates/certificates-overview/), [GitHub's code-signing guidance](https://docs.github.com/en/actions/how-tos/deploy/deploy-to-third-party-platforms/sign-xcode-applications), and [AltStore's Windows setup](https://faq.altstore.io/altstore-classic/how-to-install-altstore-windows).

## Local Mac build

With Xcode and Haxe installed, run from the repository root:

```sh
bash tools/ios/setup.sh
bash tools/ios/build.sh
```

The scripts intentionally refuse to run a native build on Windows. Local Haxe code generation can check source compatibility, but it is not an iOS binary build. Mobile UI, touch controls, audio and gameplay still need testing on a real device.
