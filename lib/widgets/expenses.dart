
import 'package:expense_tracker/models/expense.dart';
import 'package:expense_tracker/screens/login_screen.dart';
import 'package:expense_tracker/widgets/chart/chart.dart';
import 'package:expense_tracker/widgets/expenses_list/expenses_list.dart';
import 'package:expense_tracker/widgets/new_expense.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hive/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';

class Expenses extends StatefulWidget {
  const Expenses({super.key});

  @override
  State<Expenses> createState() {
    return _ExpensesState();
  }
}

class _ExpensesState extends State<Expenses> {
  late Box<Expense> _expenseBox;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  bool _isSearching = false;
  String _username = '';
  String _greeting = '';
  List<Expense> _registeredExpenses = [];

  @override
  void initState() {
    super.initState();
    _expenseBox = Hive.box<Expense>('expenses');
    _loadUsername();
    _loadExpenses();
  }

  void _loadUsername() async {
    final prefs = await SharedPreferences.getInstance();
    final username = prefs.getString('loggedInUser');
    if (username != null) {
      setState(() {
        _username = username;
        _greeting = _getGreeting();
        _loadExpenses();
      });
    }
  }

  void _loadExpenses() {
    setState(() {
      _registeredExpenses = _expenseBox.values
          .where((expense) => expense.userId == _username)
          .toList();
    });
  }

  String _getGreeting() {
    final hour = TimeOfDay.now().hour;
    if (hour < 12) {
      return 'Good Morning, $_username';
    }
    if (hour < 17) {
      return 'Good Afternoon, $_username';
    }
    return 'Good Evening, $_username';
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openAddExpenseOverlay() {
    HapticFeedback.mediumImpact();
    showModalBottomSheet(
      useSafeArea: true,
      isScrollControlled: true,
      context: context,
      builder: (ctx) => NewExpense(
        onAddExpense: _addExpense,
        userId: _username,
      ),
    );
  }

  void _openEditExpenseOverlay(Expense expense) {
    showModalBottomSheet(
      useSafeArea: true,
      isScrollControlled: true,
      context: context,
      builder: (ctx) => NewExpense(
        expense: expense,
        onAddExpense: (editedExpense) {
          _updateExpense(expense, editedExpense);
        },
        userId: _username,
      ),
    );
  }

  void _addExpense(Expense expense) {
    final newExpense = Expense(
      title: expense.title,
      amount: expense.amount,
      date: expense.date,
      category: expense.category,
      userId: _username,
    );
    _expenseBox.add(newExpense);
    _loadExpenses();
  }

  void _updateExpense(Expense oldExpense, Expense newExpense) {
    final index = _expenseBox.values.toList().indexOf(oldExpense);
    final updatedExpense = Expense(
      title: newExpense.title,
      amount: newExpense.amount,
      date: newExpense.date,
      category: newExpense.category,
      userId: _username,
    );
    _expenseBox.putAt(index, updatedExpense);
    _loadExpenses();
  }

  void _removeExpense(Expense expense) {
    final expenseIndex = _registeredExpenses.indexOf(expense);
    setState(() {
      _registeredExpenses.remove(expense);
    });

    ScaffoldMessenger.of(context).clearSnackBars();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 3),
        content: const Text('Expense deleted.'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () {
            setState(() {
              _registeredExpenses.insert(expenseIndex, expense);
            });
          },
        ),
      ),
    ).closed.then((reason) {
      if (reason != SnackBarClosedReason.action) {
        final expenseInBox = _expenseBox.values.firstWhere(
            (e) => e.title == expense.title && e.amount == expense.amount);
        _expenseBox.deleteAt(_expenseBox.values.toList().indexOf(expenseInBox));
      }
    });
  }

  void _logout() async {
    HapticFeedback.mediumImpact();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('isLoggedIn', false);
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (context) => const LoginScreen()),
    );
  }

  Widget _buildSearchField() {
    return TextField(
      controller: _searchController,
      autofocus: true,
      decoration: const InputDecoration(
        hintText: 'Search expenses...',
        border: InputBorder.none,
        hintStyle: TextStyle(color: Colors.white),
      ),
      style: const TextStyle(color: Colors.white, fontSize: 16.0),
      onChanged: (query) {
        setState(() {
          _searchQuery = query;
        });
      },
    );
  }

  List<Widget> _buildAppBarActions() {
    if (_isSearching) {
      return [
        IconButton(
          icon: const Icon(Icons.clear),
          onPressed: () {
            HapticFeedback.mediumImpact();
            if (_searchController.text.isEmpty) {
              setState(() {
                _isSearching = false;
                _searchQuery = '';
              });
            } else {
              _searchController.clear();
              setState(() {
                _searchQuery = '';
              });
            }
          },
        ),
      ];
    }

    return [
      IconButton(
        icon: const Icon(Icons.search),
        onPressed: () {
          HapticFeedback.mediumImpact();
          setState(() {
            _isSearching = true;
          });
        },
      ),
      IconButton(
        onPressed: _openAddExpenseOverlay,
        icon: const Icon(Icons.add),
      ),
      IconButton(
        onPressed: _logout,
        icon: const Icon(Icons.logout),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final filteredExpenses = _searchQuery.isEmpty
        ? _registeredExpenses
        : _registeredExpenses
            .where((expense) =>
                expense.title.toLowerCase().contains(_searchQuery.toLowerCase()))
            .toList();

    Widget mainContent = const Center(
      child: Text('No expenses found. Start adding some!'),
    );

    if (filteredExpenses.isNotEmpty) {
      mainContent = ExpensesList(
        expenses: filteredExpenses,
        onRemoveExpense: _removeExpense,
        onEditExpense: _openEditExpenseOverlay,
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: _isSearching
            ? _buildSearchField()
            : Text(_greeting.isEmpty ? 'Flutter ExpenseTracker' : _greeting),
        actions: _buildAppBarActions(),
      ),
      body: width < 600
          ? Column(
              children: [
                Chart(expenses: filteredExpenses),
                Expanded(
                  child: mainContent,
                ),
              ],
            )
          : Row(children: [
              Expanded(
                child: Chart(expenses: filteredExpenses),
              ),
              Expanded(
                child: mainContent,
              ),
            ]),
    );
  }
}
