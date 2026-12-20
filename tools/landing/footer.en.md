## Get it

{{title}} is one of the nine courses of [Learn Things]({{home}}), a native macOS app. The courses share one window, and with it the study history, search across every course, bookmarks and notes, and a daily review of the exercises and questions in SQL, Parsers, Rust, Go and Shell. The course and its code live in that repository.

**Download** the app from the [latest release]({{home}}/releases/latest): macOS 26 or later, on Apple silicon. The app is signed but not notarized by Apple, so the first time macOS refuses to open it: open **System Settings › Privacy & Security** and click **Open Anyway**, which asks for an administrator's password once. The release notes have the steps.{{requirement}}

**Or build it** with Swift 6.2 (Xcode 26 or the matching command line tools):

```bash
git clone {{home}}.git
```

```bash
cd learn-things && ./build.sh run -route {{course}}
```

`-route {{course}}` opens the app on this course. After that it reopens where you left off.

## The other courses

{{others}}

{{#standalone}}
## The standalone app

This course used to be an app of its own. Its last version is kept at the [`standalone-final`](https://github.com/{{owner}}/{{repo}}/tree/standalone-final) tag of this repository.

{{/standalone}}
## License

MIT. See [LICENSE](LICENSE).
