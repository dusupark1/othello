// mcts.dart
//
// Created by Dusu Park on 2026-10-18.
// Copyright © 2026 Dusu Park. All rights reserved.

import 'dart:math' as math;

/// A state of the game, i.e. the game board. These are the only functions which are
/// absolutely necessary to implement UCT in any 2-player complete information deterministic
/// zero-sum game, although they can be enhanced and made quicker, for example by using a
/// GetRandomMove() function to generate a random move during rollout.
/// By convention the players are numbered 1 and 2.
abstract class GameState<M> {
  int playerJustMoved = 2;
  List<String> modes = ['Human vs Human', 'Human vs AI', 'AI vs Human', 'AI vs AI'];
  int mode = 0;
  int winner = -1;

  bool canUndo();
  bool canPass();

  int player() => 3 - playerJustMoved;

  bool isAI() => ((mode == 2 || mode == 3) && player() == 1)
      || ((mode == 1 || mode == 3) && player() == 2);

  bool isOver() => winner != -1;

  // Create a deep clone of this game state.
  GameState<M> clone();

  void reset() {
    playerJustMoved = 2;
    winner = -1;
  }

  void check() {
    double result = getResult(playerJustMoved);
    if (result == 1.0) {
      winner = playerJustMoved;
    } else if (result == 0.0) {
      winner = player();
    } else if (result == 0.5) {
      winner = 0;
    }
  }

  void undo();
  void pass();
  void resign();

  // Update a state by carrying out the given move. Must update playerJustMoved.
  void doMove(M move);

  // Get all possible moves from this state.
  List<M> getMoves();

  // Get the game result from the viewpoint of playerJustMoved.
  double getResult(int playerJustMoved);
}

/// A node in the game tree. Note wins is always from the viewpoint of playerJustMoved.
class Node<M> {
  final M? move; // the move that got us to this node - "None" for the root node
  final Node<M>? parent; // "None" for the root node
  final List<Node<M>> children = [];
  double wins = 0;
  int visits = 0;
  final List<M> untriedMoves; // future child nodes
  final int playerJustMoved; // the only part of the state that the Node needs later

  Node({this.move, this.parent, required GameState<M> state})
      : untriedMoves = List<M>.from(state.getMoves()),
        playerJustMoved = state.playerJustMoved;

  /// Use the UCB1 formula to select a child node.
  Node<M> uctSelectChild([double uctk = 1.41421356]) {
    return children.reduce((a, b) {
      final aValue =
          a.wins / a.visits + uctk * math.sqrt(math.log(visits) / a.visits);
      final bValue =
          b.wins / b.visits + uctk * math.sqrt(math.log(visits) / b.visits);
      return aValue >= bValue ? a : b;
    });
  }

  /// Remove move from untriedMoves and add a new child node for this move.
  /// Return the added child node.
  Node<M> addChild(M move, GameState<M> state) {
    final node = Node<M>(move: move, parent: this, state: state);
    untriedMoves.remove(move);
    children.add(node);
    return node;
  }

  /// Update this node - one additional visit and result additional wins.
  void update(double result) {
    visits++;
    wins += result;
  }
}

/// Finds an immediate winning move for the current player, or a forced block against the opponent.
M? findImmediateWinOrBlock<M>(GameState<M> state) {
  final moves = state.getMoves();
  if (moves.isEmpty) return null;
  final currentPlayer = state.player();
  final opponentPlayer = 3 - currentPlayer;

  // 1. Check if current player can win in 1 move
  for (final m in moves) {
    final copy = state.clone();
    copy.doMove(m);
    if (copy.winner == currentPlayer) {
      return m;
    }
  }

  // 2. Check if opponent could win on their next turn, and block it
  for (final m in moves) {
    final copy = state.clone();
    copy.playerJustMoved = currentPlayer; // Sets current turn to opponent
    copy.doMove(m);
    if (copy.winner == opponentPlayer) {
      return m;
    }
  }

  return null;
}

/// Selects a move for rollout, prioritizing high-value corners if available.
M _selectRolloutMove<M>(List<M> moves, math.Random random) {
  for (final m in moves) {
    if (m is (int, int)) {
      final (r, c) = m;
      if ((r == 0 || r == 7) && (c == 0 || c == 7)) {
        return m;
      }
    }
  }
  return moves[random.nextInt(moves.length)];
}

/// Conducts a UCT (Upper Confidence bounds applied to Trees) MCTS search
/// for [iterMax] iterations starting from [rootState].
M uct<M>(GameState<M> rootState, int iterMax, {bool verbose = false}) {
  final forced = findImmediateWinOrBlock(rootState);
  if (forced != null) {
    return forced;
  }

  final root = Node<M>(state: rootState);
  final random = math.Random();

  for (var i = 0; i < iterMax; i++) {
    var node = root;
    final state = rootState.clone();

    // Select
    while (node.untriedMoves.isEmpty && node.children.isNotEmpty) {
      node = node.uctSelectChild();
      state.doMove(node.move as M);
    }

    // Expand
    if (node.untriedMoves.isNotEmpty) {
      final m = node.untriedMoves[random.nextInt(node.untriedMoves.length)];
      state.doMove(m);
      node = node.addChild(m, state);
    }

    // Rollout - fast random rollout with corner bias
    while (!state.isOver()) {
      final moves = state.getMoves();
      if (moves.isEmpty) {
        if (state.canPass()) {
          state.pass();
          if (state.getMoves().isEmpty) break;
        } else {
          break;
        }
      } else {
        final m = _selectRolloutMove(moves, random);
        state.doMove(m);
      }
    }

    // Backpropagate
    Node<M>? currNode = node;
    while (currNode != null) {
      currNode.update(state.getResult(currNode.playerJustMoved));
      currNode = currNode.parent;
    }
  }

  if (root.children.isEmpty) {
    return rootState.getMoves().first;
  }

  root.children.sort((a, b) => a.visits.compareTo(b.visits));
  return root.children.last.move as M;
}
