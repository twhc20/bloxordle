enum Orientation { standing, flatX, flatY }

enum Direction { up, down, left, right }

class BlockState {
  int x;
  int y;
  Orientation orientation;

  int prevX;
  int prevY;
  Orientation prevOrientation;
  Direction? lastDirection;

  /// 0.0 = start of roll, 1.0 = completed roll
  double rollProgress = 1.0;

  BlockState({
    required this.x,
    required this.y,
    this.orientation = Orientation.standing,
  }) : prevX = x,
       prevY = y,
       prevOrientation = orientation;

  bool get isRolling => rollProgress < 1.0;

  /// Returns all grid cells (x, y) currently occupied by the block.
  List<Point<int>> get occupiedCells {
    switch (orientation) {
      case Orientation.standing:
        return [Point(x, y)];
      case Orientation.flatX:
        return [Point(x, y), Point(x + 1, y)];
      case Orientation.flatY:
        return [Point(x, y), Point(x, y + 1)];
    }
  }

  /// Starts a roll in [dir] if not already mid-roll. Returns true if a roll started.
  bool roll(Direction dir) {
    if (isRolling) return false;

    prevX = x;
    prevY = y;
    prevOrientation = orientation;
    lastDirection = dir;

    switch (orientation) {
      case Orientation.standing:
        if (dir == Direction.right) {
          x += 1;
          orientation = Orientation.flatX;
        } else if (dir == Direction.left) {
          x -= 2;
          orientation = Orientation.flatX;
        } else if (dir == Direction.down) {
          y += 1;
          orientation = Orientation.flatY;
        } else if (dir == Direction.up) {
          y -= 2;
          orientation = Orientation.flatY;
        }
        break;

      case Orientation.flatX:
        if (dir == Direction.right) {
          x += 2;
          orientation = Orientation.standing;
        } else if (dir == Direction.left) {
          x -= 1;
          orientation = Orientation.standing;
        } else if (dir == Direction.down) {
          y += 1;
        } else if (dir == Direction.up) {
          y -= 1;
        }
        break;

      case Orientation.flatY:
        if (dir == Direction.right) {
          x += 1;
        } else if (dir == Direction.left) {
          x -= 1;
        } else if (dir == Direction.down) {
          y += 2;
          orientation = Orientation.standing;
        } else if (dir == Direction.up) {
          y -= 1;
          orientation = Orientation.standing;
        }
        break;
    }

    rollProgress = 0.0;
    return true;
  }

  void update(double dt, {double rollDuration = 0.18}) {
    if (!isRolling) return;
    rollProgress = (rollProgress + dt / rollDuration).clamp(0.0, 1.0);
  }
}

class Point<T> {
  final T x, y;
  const Point(this.x, this.y);
}
