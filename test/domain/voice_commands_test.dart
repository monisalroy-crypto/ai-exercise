import 'package:ai_exercise/domain/voice_commands.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('short phrases map to commands', () {
    expect(commandFrom('Done'), VoiceCommand.done);
    expect(commandFrom('next'), VoiceCommand.done);
    expect(commandFrom('skip rest'), VoiceCommand.skipRest);
    expect(commandFrom('skip'), VoiceCommand.skip);
    expect(commandFrom('pause please'), VoiceCommand.pause);
    expect(commandFrom("OK let's go"), VoiceCommand.resume);
    expect(commandFrom('say again'), VoiceCommand.repeat);
  });

  test('long sentences and unknown words are ignored', () {
    expect(commandFrom('stand an arm\'s length from a wall and push'), isNull);
    expect(commandFrom('banana'), isNull);
    expect(commandFrom(''), isNull);
  });
}
