import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:window_manager/window_manager.dart';

import 'mcts.dart';
import 'ui.dart';

const String appTitle = 'Othello';

typedef Move = (int row, int col);

const Color forest = Color(0xFF176B55);
const Color felt = Color(0xFF1E8268);
const Color gold = Color(0xFFFFD700);

class OthelloState extends GameState<Move> {
  final int size;
  late List<List<int>> board;
  List<Move> moves = [];
  final List<List<List<int>>> _boardHistory = [];
  final List<int> _playerHistory = [];

  OthelloState._raw(this.size);

  String playerName(int player) => player == 1 ? 'Black' : 'White';
  String currentPlayerName() => playerName(player());

  String get status {
    if (isOver()) {
      if (winner == 0) return 'It is a draw.';
      return '${playerName(winner)} wins!';
    }
    if (isAI()) {
      return '${playerName(player())} is thinking...';
    }
    return 'It is ${playerName(player())}\'s turn.';
  }

  OthelloState([this.size = 8]) {
    assert(size % 2 == 0);
    reset();
  }

  @override
  void reset() {
    super.reset();
    playerJustMoved = 2; // Player 1 (Black) moves first
    winner = -1;
    moves.clear();
    _boardHistory.clear();
    _playerHistory.clear();
    board = List.generate(size, (_) => List.filled(size, 0));
    final half = size ~/ 2;
    board[half][half] = 1;
    board[half - 1][half - 1] = 1;
    board[half][half - 1] = 2;
    board[half - 1][half] = 2;
  }

  @override
  OthelloState clone() {
    final state = OthelloState._raw(size);
    state.playerJustMoved = playerJustMoved;
    state.mode = mode;
    state.winner = winner;
    state.board = List.generate(size, (i) => List.from(board[i]));
    state.moves = List.from(moves);
    return state;
  }

  (int black, int white) get score {
    var black = 0;
    var white = 0;
    for (var r = 0; r < size; r++) {
      for (var c = 0; c < size; c++) {
        if (board[r][c] == 1) black++;
        if (board[r][c] == 2) white++;
      }
    }
    return (black, white);
  }

  @override
  void doMove(Move move) {
    final (x, y) = move;
    assert(isOnBoard(x, y) && board[x][y] == 0);

    _boardHistory.add(List.generate(size, (i) => List.from(board[i])));
    _playerHistory.add(playerJustMoved);
    moves.add(move);

    final sandwiched = getAllSandwichedCounters(x, y);
    playerJustMoved = player();
    board[x][y] = playerJustMoved;
    for (final (a, b) in sandwiched) {
      board[a][b] = playerJustMoved;
    }

    _checkGameOver();
  }

  void _checkGameOver() {
    final nextMoves = getMoves();
    if (nextMoves.isEmpty) {
      playerJustMoved = player();
      final prevMoves = getMoves();
      playerJustMoved = player();

      if (prevMoves.isEmpty) {
        check();
      }
    }
  }

  @override
  List<Move> getMoves() {
    final legalMoves = <Move>[];
    for (var x = 0; x < size; x++) {
      for (var y = 0; y < size; y++) {
        if (board[x][y] == 0 && existsSandwichedCounter(x, y)) {
          legalMoves.add((x, y));
        }
      }
    }
    return legalMoves;
  }

  Set<int> get legalMoveIndices {
    final set = <int>{};
    for (final (r, c) in getMoves()) {
      set.add(r * size + c);
    }
    return set;
  }

  bool isOnBoard(int x, int y) => x >= 0 && x < size && y >= 0 && y < size;

  List<Move> adjacentEnemyDirections(int x, int y) {
    final dirs = <Move>[];
    const offsets = [
      (0, 1), (1, 1), (1, 0), (1, -1),
      (0, -1), (-1, -1), (-1, 0), (-1, 1)
    ];
    for (final (dx, dy) in offsets) {
      if (isOnBoard(x + dx, y + dy) && board[x + dx][y + dy] == playerJustMoved) {
        dirs.add((dx, dy));
      }
    }
    return dirs;
  }

  bool existsSandwichedCounter(int x, int y) {
    for (final (dx, dy) in adjacentEnemyDirections(x, y)) {
      if (sandwichedCounters(x, y, dx, dy).isNotEmpty) return true;
    }
    return false;
  }

  List<Move> getAllSandwichedCounters(int x, int y) {
    final sandwiched = <Move>[];
    for (final (dx, dy) in adjacentEnemyDirections(x, y)) {
      sandwiched.addAll(sandwichedCounters(x, y, dx, dy));
    }
    return sandwiched;
  }

  List<Move> sandwichedCounters(int x, int y, int dx, int dy) {
    var curX = x + dx;
    var curY = y + dy;
    final sandwiched = <Move>[];
    while (isOnBoard(curX, curY) && board[curX][curY] == playerJustMoved) {
      sandwiched.add((curX, curY));
      curX += dx;
      curY += dy;
    }
    if (isOnBoard(curX, curY) && board[curX][curY] == 3 - playerJustMoved) {
      return sandwiched;
    }
    return [];
  }

  @override
  double getResult(int playerJustMoved) {
    final (blackCount, whiteCount) = score;
    final justMovedCount = playerJustMoved == 1 ? blackCount : whiteCount;
    final notJustMovedCount = playerJustMoved == 1 ? whiteCount : blackCount;

    if (justMovedCount > notJustMovedCount) return 1.0;
    if (notJustMovedCount > justMovedCount) return 0.0;
    return 0.5;
  }

  @override
  bool canUndo() => _boardHistory.isNotEmpty && !isOver();

  @override
  void undo() {
    if (!canUndo()) return;
    board = _boardHistory.removeLast();
    playerJustMoved = _playerHistory.removeLast();
    if (moves.isNotEmpty) moves.removeLast();
    winner = -1;
  }

  @override
  bool canPass() => getMoves().isEmpty && !isOver();

  @override
  void pass() {
    if (!canPass()) return;
    _boardHistory.add(List.generate(size, (i) => List.from(board[i])));
    _playerHistory.add(playerJustMoved);
    playerJustMoved = 3 - playerJustMoved;
    _checkGameOver();
  }

  @override
  void resign() {
    if (isOver()) return;
    winner = playerJustMoved;
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (!kIsWeb && (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
    await windowManager.ensureInitialized();

    const windowOptions = WindowOptions(
      size: Size(440, 770),
      center: true,
      title: appTitle,
    );

    windowManager.waitUntilReadyToShow(windowOptions, () async {
      await windowManager.show();
      await windowManager.focus();
    });
  }

  runApp(const OthelloApp());
}

class OthelloApp extends StatelessWidget {
  const OthelloApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: appTitle,
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xff176b55),
        brightness: Brightness.light,
      ),
      scaffoldBackgroundColor: const Color(0xFFF5F3EB),
      useMaterial3: true,
    ),
    home: const GamePage(),
  );
}

class GamePage extends StatefulWidget {
  const GamePage({super.key});

  @override
  State<GamePage> createState() => _GamePageState();
}

class _GamePageState extends State<GamePage> {
  final state = OthelloState();

  @override
  void initState() {
    super.initState();
    if (state.isAI()) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _aiMove());
    }
  }

  void _new() {
    setState(() {
      state.reset();
    });
    if (state.isAI()) _aiMove();
  }

  void _undo() {
    if (state.isAI() || !state.canUndo()) return;
    setState(() {
      state.undo();
      if (state.isAI() && state.canUndo()) {
        state.undo();
      }
    });
  }

  void _pass() {
    if (state.isAI() || !state.canPass()) return;
    setState(() {
      state.pass();
    });
    if (state.isAI()) _aiMove();
  }

  Future<void> _resign() async {
    if (state.isAI() || state.isOver()) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        // title: const Text('Resign Game'),
        content: Text('${state.currentPlayerName()}, do you want to resign?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('No'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Yes'),
          ),
        ],
      ),
    );
    if (confirm == true && mounted) {
      setState(() {
        state.resign();
      });
    }
  }

  void _makeMove(Move move) {
    if (state.isAI() || state.isOver() || state.board[move.$1][move.$2] != 0) return;
    setState(() {
      state.doMove(move);
    });
    if (state.isOver()) return;
    if (state.isAI()) {
      _aiMove();
    } else if (state.canPass()) {
      _autoPass();
    }
  }

  Future<void> _aiMove() async {
    if (!mounted || state.isOver() || !state.isAI()) return;

    if (state.getMoves().isEmpty) {
      if (state.canPass()) {
        setState(() {
          state.pass();
        });
        if (!state.isOver() && state.isAI()) {
          _aiMove();
        }
      }
      return;
    }

    // Short UI delay so human visualizes the AI turn
    await Future<void>.delayed(const Duration(milliseconds: 250));
    if (!mounted || state.isOver() || !state.isAI()) return;

    final move = uct(state, 1500, verbose: false);

    if (!mounted || state.isOver()) return;

    setState(() {
      state.doMove(move);
    });

    if (!state.isOver()) {
      if (state.isAI()) {
        _aiMove();
      } else if (state.canPass()) {
        _autoPass();
      }
    }
  }

  void _autoPass() {
    if (state.canPass() && !state.isAI()) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${state.currentPlayerName()} has no legal moves and passes.'),
          duration: const Duration(seconds: 2),
        ),
      );
      setState(() {
        state.pass();
      });
      if (state.isAI()) _aiMove();
    }
  }

  Future<void> _selectMode() async {
    final selected = await showCupertinoStylePicker(
      context,
      title: 'Select mode (Black vs White)',
      options: state.modes,
      selected: state.mode,
    );
    if (selected == null) return;
    if (mounted) {
      setState(() {
        state.mode = selected;
      });
      if (state.isAI()) _aiMove();
    }
  }

  @override
  Widget build(BuildContext context) {
    final (blackScore, whiteScore) = state.score;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            children: [
              // Scoreboard Card
              Container(
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.05),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _ScoreBadge(
                      label: 'Black',
                      score: blackScore,
                      isCurrentTurn: !state.isOver() && state.player() == 1,
                      color: const Color(0xFF171B19),
                    ),
                    const Text('vs', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
                    _ScoreBadge(
                      label: 'White',
                      score: whiteScore,
                      isCurrentTurn: !state.isOver() && state.player() == 2,
                      color: Colors.white,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              // Board Area
              Expanded(
                child: Center(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final side = math.min(constraints.maxWidth, constraints.maxHeight);
                      return SizedBox(
                        width: side,
                        height: side,
                        child: _BoardWidget(
                          size: state.size,
                          board: state.board,
                          legal: state.legalMoveIndices,
                          onTap: (row, col) => _makeMove((row, col)),
                        ),
                      );
                    },
                  ),
                ),
              ),
              const SizedBox(height: 16),
              // Status text
              SizedBox(
                height: 40,
                child: Center(
                  child: Text(
                    state.status,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: state.isOver() ? const Color(0xFF176B55) : Colors.black87,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          height: 48,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: const BoxDecoration(
            color: Color(0xfffafafa),
            border: Border(top: BorderSide(color: Color(0xffdddddd))),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              toolbarButton('New', _new),
              toolbarButton('Undo', !state.isAI() && state.canUndo() ? _undo : null),
              toolbarButton('Pass', !state.isAI() && state.canPass() ? _pass : null),
              toolbarButton('Resign', !state.isAI() && !state.isOver() ? _resign : null),
              toolbarButton(state.modes[state.mode], _selectMode),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScoreBadge extends StatelessWidget {
  const _ScoreBadge({
    required this.label,
    required this.score,
    required this.isCurrentTurn,
    required this.color,
  });

  final String label;
  final int score;
  final bool isCurrentTurn;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color,
                border: Border.all(color: Colors.black26),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontWeight: isCurrentTurn ? FontWeight.bold : FontWeight.normal,
                color: isCurrentTurn ? Colors.black : Colors.black54,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          '$score',
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: isCurrentTurn ? const Color(0xFF176B55) : Colors.black87,
          ),
        ),
      ],
    );
  }
}

class _BoardWidget extends StatelessWidget {
  const _BoardWidget({
    required this.size,
    required this.board,
    required this.legal,
    required this.onTap,
  });

  final int size;
  final List<List<int>> board;
  final Set<int> legal;
  final void Function(int row, int col) onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: forest,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.2),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: AspectRatio(
          aspectRatio: 1.0,
          child: GridView.builder(
            physics: const NeverScrollableScrollPhysics(),
            itemCount: size * size,
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: size,
            ),
            itemBuilder: (context, index) {
              final row = index ~/ size;
              final col = index % size;
              final cell = board[row][col];
              final isLegal = legal.contains(index);

              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onTap(row, col),
                child: Container(
                  decoration: BoxDecoration(
                    color: felt,
                    border: Border.all(
                      color: Colors.black12,
                      width: 0.5,
                    ),
                  ),
                  child: Center(
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        if (cell != 0)
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            margin: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: cell == 1
                                  ? const RadialGradient(
                                      colors: [Color(0xFF3A3A3A), Color(0xFF111111)],
                                      center: Alignment(-0.3, -0.3),
                                    )
                                  : const RadialGradient(
                                      colors: [Colors.white, Color(0xFFE0E0E0)],
                                      center: Alignment(-0.3, -0.3),
                                    ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.3),
                                  blurRadius: 4,
                                  offset: const Offset(1, 2),
                                ),
                              ],
                            ),
                          ),
                        if (cell == 0 && isLegal)
                          Container(
                            width: 10,
                            height: 10,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: gold.withValues(alpha: 0.85),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.2),
                                  blurRadius: 2,
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
