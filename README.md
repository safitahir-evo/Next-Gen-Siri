# SiriAI (stock Siri edition)

Keeps **stock Siri**: same side-button/"Hey Siri" activation, same Siri screen, same microphone and recognition, same Siri voice.
SiriAI only changes **what Siri answers**: it takes what you said, asks Claude / ChatGPT / Gemini, and puts the AI's text
into Siri's reply bubble. Siri then shows it and speaks it with its own voice.

## How it works
Inside `SiriViewService` (Siri's UI process) the tweak
1. watches the ACE objects Siri builds and reads the recognised speech (`SASSpeechRecognized`),
2. sends it to your chosen AI in the background,
3. when Siri's UI asks for the reply text (`SAUIAssistantUtteranceView -text / -speakableText`) it returns the AI's answer instead.

Phone commands (timers, calls, music, toggles...) are left to real Siri by default. Turn that off in settings if you want the AI to answer everything.

## Install via GitHub
1. Upload this folder to a new GitHub repo (keep `.github`). 2. Actions tab -> *Build SiriAI*.
3. Download artifact `SiriAI-rootless` or `SiriAI-rootful`. 4. Install the `.deb`, respring.
5. Settings -> SiriAI -> add an API key. 6. Ask Siri a question ("why is the sky blue").

## If it doesn't work (honest part)
Siri's private class names change between iOS versions and I couldn't test on a device. Everything is logged to
`/var/mobile/Library/Logs/SiriAI.log` (open with Filza). Read it after asking Siri one question:
* `GAVE UP: AceObject=0 ...` -> those class names differ on your iOS; send me the log and your iOS version.
* `hooked ...` lines but no `Asking AI:` -> the speech class name/format differs; the `ACE <ClassName> keys=[...]` lines show what Siri actually sends.
* `Asking AI` then `AI error: ...` -> key/model/network problem (SiriViewService is sandboxed; if the error is a network denial the request must move to another process).
* API keys are stored in plain text in com.siriai.prefs.plist.
