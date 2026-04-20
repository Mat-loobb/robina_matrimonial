import os

file_path = r'd:\robina_matromoniall\lib\screens\calls\call_screens.dart'

with open(file_path, 'r', encoding='utf-8') as f:
    content = f.read()

# Replace AudioCallScreen WillPopScope
audio_target = """    return WillPopScope(
      onWillPop: () async {
        _minimize();
        return false;
      },"""

audio_replacement = """    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bool didPop, dynamic result) async {
        if (didPop) return;
        _minimize();
      },"""

if audio_target in content:
    content = content.replace(audio_target, audio_replacement)
    print("Replaced AudioCallScreen WillPopScope")
else:
    print("Could not find AudioCallScreen target")

# Replace VideoCallScreen WillPopScope
video_target = """    return WillPopScope(
      onWillPop: () async {
        _minimize();
        return false;
      },"""

# Since both are identical, .replace will catch both if they match.
# But let's be safe.

with open(file_path, 'w', encoding='utf-8') as f:
    f.write(content)
