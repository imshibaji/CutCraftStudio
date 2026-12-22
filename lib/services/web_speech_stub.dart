bool isWebSpeechSupportedImpl() => false;

bool startWebSpeechImpl({
  required String lang,
  required void Function(String srtSoFar, String interim) onUpdate,
  required void Function(String finalSrt, String status) onDone,
}) {
  onDone('', 'Live Web Speech scan is available in Chrome/Edge Web.');
  return false;
}

void stopWebSpeechImpl() {}
