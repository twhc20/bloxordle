import 'package:flame/game.dart';
import 'package:material_ui/material_ui.dart';

import 'bloxordle_game.dart';

void main() {
  runApp(
    const MaterialApp(
      home: Scaffold(
        body: GameWidget.controlled(gameFactory: BloxordleGame.new),
      ),
    ),
  );
}
