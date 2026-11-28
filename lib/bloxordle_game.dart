import 'dart:collection';
import 'dart:math' as math;

import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:material_ui/material_ui.dart' hide Orientation;
import 'package:flutter/services.dart';

import 'block_state.dart';

class _Vec3 {
  final double x;
  final double y;
  final double z;
  const _Vec3(this.x, this.y, this.z);
}

class BloxordleGame extends FlameGame with KeyboardEvents {
  // Tile dimensions
  static const double tileWidth = 64.0;
  static const double tileHeight = 32.0;
  static const double blockUnitHeight = 40.0; // Height per 1 unit of Z
  static const double rollDuration = 0.18; // Seconds per roll
  static const double viewRotation = math.pi / 12;

  // Grid layout (1 = normal tile, 0 = empty hole)
  final List<List<int>> levelGrid = [
    [1, 1, 1, 1, 1],
    [1, 1, 1, 1, 1],
    [1, 1, 1, 1, 1],
    [1, 1, 1, 1, 1],
    [1, 1, 1, 1, 1],
  ];

  late BlockState block;
  late Vector2 origin;
  final Queue<Direction> _pendingMoves = Queue<Direction>();

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    origin = Vector2(size.x / 2, size.y / 4);
    block = BlockState(x: 1, y: 1);
  }

  @override
  void update(double dt) {
    super.update(dt);
    block.update(dt, rollDuration: rollDuration);
    if (!block.isRolling && _pendingMoves.isNotEmpty) {
      block.roll(_pendingMoves.removeFirst());
    }
  }

  /// Converts Grid (x, y, z) to Screen coordinates (px, py)
  Vector2 gridToScreen(double gx, double gy, [double gz = 0]) {
    final centerX = levelGrid.first.length / 2;
    final centerY = levelGrid.length / 2;
    final dx = gx - centerX;
    final dy = gy - centerY;
    final rotatedX =
        centerX + dx * math.cos(viewRotation) - dy * math.sin(viewRotation);
    final rotatedY =
        centerY + dx * math.sin(viewRotation) + dy * math.cos(viewRotation);
    final sx = origin.x + (rotatedX - rotatedY) * (tileWidth / 2);
    final sy =
        origin.y +
        (rotatedX + rotatedY) * (tileHeight / 2) -
        (gz * blockUnitHeight);
    return Vector2(sx, sy);
  }

  @override
  KeyEventResult onKeyEvent(
    KeyEvent event,
    Set<LogicalKeyboardKey> keysPressed,
  ) {
    if (event is KeyDownEvent) {
      Direction? direction;
      if (keysPressed.contains(LogicalKeyboardKey.arrowRight) ||
          keysPressed.contains(LogicalKeyboardKey.keyD)) {
        direction = Direction.up;
      } else if (keysPressed.contains(LogicalKeyboardKey.arrowLeft) ||
          keysPressed.contains(LogicalKeyboardKey.keyA)) {
        direction = Direction.down;
      } else if (keysPressed.contains(LogicalKeyboardKey.arrowDown) ||
          keysPressed.contains(LogicalKeyboardKey.keyS)) {
        direction = Direction.right;
      } else if (keysPressed.contains(LogicalKeyboardKey.arrowUp) ||
          keysPressed.contains(LogicalKeyboardKey.keyW)) {
        direction = Direction.left;
      }

      if (direction != null) {
        if (block.isRolling) {
          _pendingMoves.add(direction);
        } else {
          block.roll(direction);
        }
      }
    }
    return KeyEventResult.handled;
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);

    _renderGrid(canvas);
    _renderBlock(canvas);
  }

  void _renderGrid(Canvas canvas) {
    final paintTop = Paint()..color = const Color(0xFF8C9EFF);
    final paintSideLeft = Paint()..color = const Color(0xFF536DFE);
    final paintSideRight = Paint()..color = const Color(0xFF3D5AFE);

    for (int y = 0; y < levelGrid.length; y++) {
      for (int x = 0; x < levelGrid[y].length; x++) {
        if (levelGrid[y][x] == 1) {
          final topLeft = gridToScreen(x.toDouble(), y.toDouble());
          final topRight = gridToScreen((x + 1).toDouble(), y.toDouble());
          final bottomRight = gridToScreen(
            (x + 1).toDouble(),
            (y + 1).toDouble(),
          );
          final bottomLeft = gridToScreen(x.toDouble(), (y + 1).toDouble());

          // Top Face
          final topPath = Path()
            ..moveTo(topLeft.x, topLeft.y)
            ..lineTo(topRight.x, topRight.y)
            ..lineTo(bottomRight.x, bottomRight.y)
            ..lineTo(bottomLeft.x, bottomLeft.y)
            ..close();
          canvas.drawPath(topPath, paintTop);

          // 3D Depth Sides
          const depth = 12.0;
          final leftPath = Path()
            ..moveTo(bottomLeft.x, bottomLeft.y)
            ..lineTo(bottomRight.x, bottomRight.y)
            ..lineTo(bottomRight.x, bottomRight.y + depth)
            ..lineTo(bottomLeft.x, bottomLeft.y + depth)
            ..close();
          canvas.drawPath(leftPath, paintSideLeft);

          final rightPath = Path()
            ..moveTo(bottomRight.x, bottomRight.y)
            ..lineTo(topRight.x, topRight.y)
            ..lineTo(topRight.x, topRight.y + depth)
            ..lineTo(bottomRight.x, bottomRight.y + depth)
            ..close();
          canvas.drawPath(rightPath, paintSideRight);
        }
      }
    }
  }

  (double sx, double sy, double sz) _dimensionsFor(Orientation o) {
    return (
      o == Orientation.flatX ? 2.0 : 1.0,
      o == Orientation.flatY ? 2.0 : 1.0,
      o == Orientation.standing ? 2.0 : 1.0,
    );
  }

  /// Rotates a 3D point on the starting block around the active ground hinge edge.
  _Vec3 _rotateCorner(
    double x,
    double y,
    double z,
    double startX,
    double startY,
    double sx,
    double sy,
    Direction? dir,
    double theta,
  ) {
    final cosT = math.cos(theta);
    final sinT = math.sin(theta);

    switch (dir) {
      case Direction.right:
        // Hinge along right edge: x = startX + sx, z = 0
        final hingeX = startX + sx;
        final dx = x - hingeX;
        return _Vec3(hingeX + dx * cosT + z * sinT, y, z * cosT - dx * sinT);

      case Direction.left:
        // Hinge along left edge: x = startX, z = 0
        final dx = x - startX;
        return _Vec3(startX + dx * cosT - z * sinT, y, z * cosT + dx * sinT);

      case Direction.down:
        // Hinge along bottom-front edge: y = startY + sy, z = 0
        final hingeY = startY + sy;
        final dy = y - hingeY;
        return _Vec3(x, hingeY + dy * cosT + z * sinT, z * cosT - dy * sinT);

      case Direction.up:
        // Hinge along top-back edge: y = startY, z = 0
        final dy = y - startY;
        return _Vec3(x, startY + dy * cosT - z * sinT, z * cosT + dy * sinT);

      case null:
        return _Vec3(x, y, z);
    }
  }

  void _renderBlock(Canvas canvas) {
    final startX = block.isRolling
        ? block.prevX.toDouble()
        : block.x.toDouble();
    final startY = block.isRolling
        ? block.prevY.toDouble()
        : block.y.toDouble();
    final startOri = block.isRolling
        ? block.prevOrientation
        : block.orientation;
    final dims = _dimensionsFor(startOri);

    final eased = Curves.easeInOutCubic.transform(block.rollProgress);
    final theta = block.isRolling ? eased * (math.pi / 2) : 0.0;

    // 8 corners of the starting cuboid: [x0..x1], [y0..y1], [0..z1]
    final x0 = startX;
    final x1 = startX + dims.$1;
    final y0 = startY;
    final y1 = startY + dims.$2;
    final z0 = 0.0;
    final z1 = dims.$3;

    final rawCorners = <_Vec3>[
      _Vec3(x0, y0, z0), // 0: back-top-bottom
      _Vec3(x1, y0, z0), // 1: right-bottom
      _Vec3(x1, y1, z0), // 2: front-bottom
      _Vec3(x0, y1, z0), // 3: left-bottom
      _Vec3(x0, y0, z1), // 4: back-top-up
      _Vec3(x1, y0, z1), // 5: right-up
      _Vec3(x1, y1, z1), // 6: front-up
      _Vec3(x0, y1, z1), // 7: left-up
    ];

    final rotated3D = rawCorners
        .map(
          (c) => _rotateCorner(
            c.x,
            c.y,
            c.z,
            startX,
            startY,
            dims.$1,
            dims.$2,
            block.lastDirection,
            theta,
          ),
        )
        .toList();

    final projected2D = rotated3D
        .map((c) => gridToScreen(c.x, c.y, c.z))
        .toList();

    // 6 faces with indices, fill paint, and stroke paint
    final faces = <({List<int> indices, Paint fill})>[
      (
        indices: [4, 5, 6, 7],
        fill: Paint()..color = const Color(0xFFFF8A65),
      ), // Top-ish face
      (
        indices: [3, 2, 6, 7],
        fill: Paint()..color = const Color(0xFFFF6E40),
      ), // Front-left face
      (
        indices: [2, 1, 5, 6],
        fill: Paint()..color = const Color(0xFFE64A19),
      ), // Front-right face
      (
        indices: [0, 1, 5, 4],
        fill: Paint()..color = const Color(0xFFBF360C),
      ), // Back-right face
      (
        indices: [0, 3, 7, 4],
        fill: Paint()..color = const Color(0xFFD84315),
      ), // Back-left face
      (
        indices: [0, 1, 2, 3],
        fill: Paint()..color = const Color(0xFF9E2A0B),
      ), // Bottom face
    ];

    // Sort back-to-front by average isometric screen depth (x + y)
    faces.sort((a, b) {
      final depthA =
          a.indices
              .map((i) => rotated3D[i].x + rotated3D[i].y)
              .reduce((sum, v) => sum + v) /
          a.indices.length;
      final depthB =
          b.indices
              .map((i) => rotated3D[i].x + rotated3D[i].y)
              .reduce((sum, v) => sum + v) /
          b.indices.length;
      return depthA.compareTo(depthB);
    });

    final edgePaint = Paint()
      ..color = const Color(0xFF5D1604)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;

    for (final face in faces) {
      final path = Path()
        ..moveTo(
          projected2D[face.indices[0]].x,
          projected2D[face.indices[0]].y,
        );
      for (int i = 1; i < face.indices.length; i++) {
        final pt = projected2D[face.indices[i]];
        path.lineTo(pt.x, pt.y);
      }
      path.close();

      canvas.drawPath(path, face.fill);
      canvas.drawPath(path, edgePaint);
    }
  }
}
